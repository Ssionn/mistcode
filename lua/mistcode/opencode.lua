-- OpenCode integration: a Snacks command palette and a Mistcode-styled side chat page.
--
-- The side panel is our own transcript page (see mistcode.opencode_page) backed
-- by the OpenCode HTTP API, not OpenCode's TUI. A new chat doesn't create or
-- show anything until the first message is sent: the palette asks for the
-- message, creates the session + queues the prompt through the API, and then
-- opens the side page.

local M = {}

local page = require("mistcode.opencode_page")

local uv = vim.uv or vim.loop
local ref_ns = vim.api.nvim_create_namespace("mistcode.opencode.ref")

local state = {
	session = nil, -- { id, title, directory }
	loaded_id = nil, -- session id whose transcript is rendered in the page
	model = nil, -- Model.Ref selected for new chats / current session
	agent = nil, -- agent id selected for new chats / current session
	agent_name = nil,
	watcher = nil, -- timer polling for the latest reply's file references
	ref_buf = nil, -- buffer with the last reference highlight
	interrupted_session = nil, -- session id stopped by the user (skip auto-jump)
	permission_busy = false,
}

local stop_watcher
local watch_reply
local editor_window

local function notify(message, level)
	vim.notify("OpenCode: " .. message, level or vim.log.levels.INFO)
end

local function project_dir()
	local root = vim.fs.root(0, { ".git", "opencode.json", ".opencode" })
	if root then
		local path = vim.fn.fnamemodify(root, ":p"):gsub("/$", "")
		return vim.fs.normalize(path)
	end
	return vim.fs.normalize(vim.fn.getcwd())
end

local function encode_location(directory)
	return "location%5Bdirectory%5D=" .. vim.uri_encode(directory, "rfc3986")
end

local function service_info()
	local state_home = vim.env.XDG_STATE_HOME
	if not state_home or state_home == "" then
		state_home = (vim.env.HOME or vim.fn.expand("~")) .. "/.local/state"
	end
	local file = io.open(state_home .. "/opencode/service.json", "r")
	if not file then
		return nil
	end
	local content = file:read("*a")
	file:close()
	local ok, data = pcall(vim.json.decode, content or "")
	if ok and type(data) == "table" and type(data.url) == "string" and type(data.password) == "string" then
		return data
	end
	return nil
end

local function parse_error(body, fallback)
	local text = vim.trim(body or "")
	if text == "" then
		return fallback
	end
	local ok, parsed = pcall(vim.json.decode, text)
	if ok and type(parsed) == "table" then
		if type(parsed.message) == "string" and parsed.message ~= "" then
			return parsed.message
		end
		local inner = parsed.error or parsed.data
		if type(inner) == "table" and type(inner.message) == "string" then
			return inner.message
		end
	end
	return text:gsub("%s+", " ")
end

local function api_cli(method, path, body, timeout)
	local cmd = { "opencode", "api", method, path }
	if body ~= nil then
		vim.list_extend(cmd, { "--data", vim.json.encode(body) })
	end
	local res = vim.system(cmd, { text = true }):wait(timeout)
	if not res then
		return nil, "opencode api timed out"
	end
	if res.code ~= 0 then
		local msg = vim.trim((res.stderr and res.stderr ~= "" and res.stderr) or res.stdout or "")
		if msg == "" then
			msg = "opencode api failed (exit " .. tostring(res.code) .. ")"
		end
		local ok, parsed = pcall(vim.json.decode, msg)
		if ok and type(parsed) == "table" and parsed.message then
			msg = parsed.message
		end
		return nil, msg
	end
	local out = vim.trim(res.stdout or "")
	if out == "" then
		return {}
	end
	local ok, data = pcall(vim.json.decode, out)
	if not ok then
		return nil, "invalid JSON from opencode api"
	end
	return data
end

local function api(method, path, body, timeout)
	timeout = timeout or 10000
	local svc = service_info()
	if svc and vim.fn.executable("curl") == 1 then
		local cmd = {
			"curl",
			"-sS",
			"--max-time",
			string.format("%.2f", timeout / 1000),
			"-u",
			"opencode:" .. svc.password,
			"-X",
			method:upper(),
			"-w",
			"\n%{http_code}",
		}
		if body ~= nil then
			vim.list_extend(cmd, { "-H", "Content-Type: application/json", "--data-binary", vim.json.encode(body) })
		end
		cmd[#cmd + 1] = svc.url .. path
		local res = vim.system(cmd, { text = true }):wait(timeout + 2000)
		if not res then
			return nil, "opencode api timed out"
		end
		local payload, status = (res.stdout or ""):match("^(.-)\n(%d%d%d)%s*$")
		if not status then
			-- The background service may not be running yet; let the CLI handle it.
			return api_cli(method, path, body, timeout)
		end
		status = tonumber(status)
		if status >= 400 then
			return nil, parse_error(payload, "opencode API error " .. tostring(status))
		end
		local out = vim.trim(payload or "")
		if out == "" then
			return {}
		end
		local ok, data = pcall(vim.json.decode, out)
		if not ok then
			return nil, "invalid JSON from opencode API"
		end
		return data
	end
	return api_cli(method, path, body, timeout)
end

local function list_sessions(directory)
	local res = vim.system({ "opencode", "session", "list", "--format", "json" }, { cwd = directory, text = true }):wait(5000)
	if not res or res.code ~= 0 then
		return nil, (res and res.stderr) or "could not list sessions"
	end
	local ok, data = pcall(vim.json.decode, res.stdout or "")
	if not ok or type(data) ~= "table" then
		return nil, "could not parse session list"
	end
	return data
end

local function time_ago(ms)
	if not ms then
		return ""
	end
	local seconds = math.max(os.time() - math.floor(ms / 1000), 0)
	local units = {
		{ 31536000, "y" },
		{ 2592000, "mo" },
		{ 604800, "w" },
		{ 86400, "d" },
		{ 3600, "h" },
		{ 60, "m" },
	}
	for _, unit in ipairs(units) do
		if seconds >= unit[1] then
			return math.floor(seconds / unit[1]) .. unit[2] .. " ago"
		end
	end
	return "just now"
end

local function truncate(text, width)
	text = vim.trim((text or ""):gsub("%s+", " "))
	if #text <= width then
		return text
	end
	return text:sub(1, width - 1) .. "…"
end

local function model_label(model)
	if not model then
		return "server default"
	end
	local label = model.providerID .. "/" .. model.id
	if model.variant then
		label = label .. " · " .. model.variant
	end
	return label
end

local function fetch_messages(session_id)
	local res = api("get", "/api/session/" .. session_id .. "/message?order=asc&limit=200")
	if res and type(res.data) == "table" then
		return res.data
	end
	return {}
end

local function fetch_permissions(session_id)
	local res = api("get", "/api/session/" .. session_id .. "/permission")
	if res and type(res.data) == "table" then
		return res.data
	end
	return {}
end

local function fetch_session_info(session_id)
	local res = api("get", "/api/session/" .. session_id)
	if res and type(res.data) == "table" then
		return res.data
	end
end

local function merge_session_info(session, info)
	if not info then
		return
	end
	if type(info.title) == "string" and info.title ~= "" then
		session.title = info.title
	end
	if type(info.model) == "table" then
		session.model = info.model
	end
	if info.agent ~= nil then
		session.agent = info.agent
	end
	if info.cost ~= nil then
		session.cost = info.cost
	end
	if type(info.tokens) == "table" then
		session.tokens = info.tokens
	end
	if state.session and state.session.id == session.id then
		if type(info.model) == "table" then
			state.model = info.model
		end
		if info.agent ~= nil then
			state.agent = info.agent
			state.agent_name = nil
		end
	end
end

local function is_active(session_id)
	local res = api("get", "/api/session/active")
	return res ~= nil and type(res.data) == "table" and res.data[session_id] ~= nil
end

local function refresh_current()
	if not state.session then
		return
	end
	local session = state.session
	local active = is_active(session.id)
	local messages = fetch_messages(session.id)
	local permissions = fetch_permissions(session.id)
	merge_session_info(session, fetch_session_info(session.id))
	if not state.session or state.session.id ~= session.id then
		return
	end
	page.render(messages, { session = session, active = active, permissions = permissions })
end

local function load_session(session, opts)
	opts = opts or {}
	local messages = fetch_messages(session.id)
	local permissions = fetch_permissions(session.id)
	merge_session_info(session, fetch_session_info(session.id))
	local active = is_active(session.id)
	if not state.session or state.session.id ~= session.id then
		return
	end
	page.render(messages, { session = session, active = active, permissions = permissions })
	if active and opts.watch ~= false then
		watch_reply(session.id, 0, session.directory or project_dir(), { jump = false })
	end
end

local function open_session(session, opts)
	opts = opts or {}
	local changed = not state.session
		or state.session.id ~= session.id
		or state.loaded_id ~= session.id
	state.session = session
	page.open(session, { focus = opts.focus })
	if changed then
		state.loaded_id = session.id
		stop_watcher()
		load_session(session, opts)
	end
end

local function show_panel(focus)
	if not state.session then
		notify("No active chat. Start a new chat first.", vim.log.levels.WARN)
		return
	end
	if page.visible() then
		if focus then
			page.focus()
		end
		return
	end
	if state.loaded_id == state.session.id then
		page.open(state.session, { focus = focus })
	else
		open_session(state.session, { focus = focus })
	end
end

local function toggle_panel()
	if page.visible() then
		page.hide()
		return
	end
	if not state.session then
		notify("No active chat. Start a new chat first.", vim.log.levels.WARN)
		return
	end
	show_panel(true)
end

local function prompt_text(title, on_submit, opts)
	opts = opts or {}
	require("mistcode.opencode_composer").open({
		title = title,
		icon = opts.icon or "󰭹",
		context = opts.context,
		draft_key = opts.draft_key or title,
		on_submit = on_submit,
	})
end

local function current_context()
	local buf = vim.api.nvim_get_current_buf()
	if vim.b[buf].opencode_panel or vim.b[buf].opencode_page or vim.bo[buf].filetype == "opencode_chat" then
		local win = editor_window()
		if win and vim.api.nvim_win_is_valid(win) then
			buf = vim.api.nvim_win_get_buf(win)
		end
	end
	if
		vim.b[buf].opencode_panel
		or vim.b[buf].opencode_page
		or vim.bo[buf].buftype ~= ""
		or vim.bo[buf].filetype == "opencode_chat"
		or vim.bo[buf].filetype == "snacks_dashboard"
	then
		return nil
	end
	local file = vim.api.nvim_buf_get_name(buf)
	if file == "" or vim.fn.filereadable(file) ~= 1 then
		return nil
	end
	file = vim.fs.normalize(vim.fn.fnamemodify(file, ":p"))
	return {
		uri = vim.uri_from_fname(file),
		name = vim.fn.fnamemodify(file, ":t"),
		description = "Current file",
	}
end

local function resolve_file(candidate, directory)
	candidate = (candidate or ""):gsub("^%s+", ""):gsub("%s+$", "")
	candidate = candidate:gsub("^<", ""):gsub(">$", "")
	candidate = candidate:gsub("^file://", "")
	candidate = candidate:gsub("^@", ""):gsub("^%./", "")
	candidate = candidate:gsub("[%),;]+$", ""):gsub("%.$", "")
	if candidate == "" or candidate:match("^https?://") then
		return nil
	end
	local function check(path)
		local stat = uv.fs_stat(path)
		if stat and stat.type == "file" then
			return vim.fs.normalize(path)
		end
	end
	if candidate:sub(1, 1) == "/" then
		return check(candidate)
	end
	if candidate:sub(1, 2) == "~/" then
		return check(vim.fn.expand(candidate))
	end
	return check(directory .. "/" .. candidate) or check(vim.fn.getcwd() .. "/" .. candidate)
end

local function parse_hash_rest(rest)
	rest = rest:gsub("[Ll]", "")
	local a, b = rest:match("^(%d+)%-(%d+)$")
	if a then
		return tonumber(a), tonumber(b)
	end
	a = rest:match("^(%d+)$")
	if a then
		return tonumber(a), tonumber(a)
	end
end

local function parse_location_token(raw, directory)
	local token = (raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
	token = token:gsub("^<", ""):gsub(">$", "")
	if token == "" or token:match("^https?://") then
		return nil
	end
	local path, s, e
	local p1, a1, b1 = token:match("^(.+):(%d+)%-(%d+)$")
	if p1 then
		path, s, e = p1, tonumber(a1), tonumber(b1)
	end
	if not path then
		local p2, a2 = token:match("^(.+):(%d+):(%d+)$")
		if p2 then
			path, s, e = p2, tonumber(a2), tonumber(a2)
		end
	end
	if not path then
		local p3, a3 = token:match("^(.+):(%d+)$")
		if p3 then
			path, s, e = p3, tonumber(a3), tonumber(a3)
		end
	end
	if not path then
		local p4, rest = token:match("^(.+)#([Ll%d%-]+)$")
		if p4 then
			local hs, he = parse_hash_rest(rest)
			if hs then
				path, s, e = p4, hs, he
			end
		end
	end
	if path then
		local resolved = resolve_file(path, directory)
		if resolved then
			return { path = resolved, start_line = s, end_line = e or s }
		end
	end
	local resolved = resolve_file(token, directory)
	if resolved then
		return { path = resolved }
	end
	return nil
end

local function extract_refs(messages, prompt_time, directory)
	local list = vim.deepcopy(messages or {})
	table.sort(list, function(a, b)
		return ((a.time and a.time.created) or 0) > ((b.time and b.time.created) or 0)
	end)

	local explicit, files = {}, {}
	local seen_explicit, seen_files = {}, {}
	local function add_explicit(ref)
		if not ref or not ref.path or not ref.start_line then
			return
		end
		local key = ref.path .. ":" .. tostring(ref.start_line) .. "-" .. tostring(ref.end_line or ref.start_line)
		if seen_explicit[key] then
			return
		end
		seen_explicit[key] = true
		table.insert(explicit, ref)
	end
	local function add_file(ref)
		if not ref or not ref.path then
			return
		end
		local key = ref.path .. ":" .. tostring(ref.start_line or "")
		if seen_files[key] then
			return
		end
		seen_files[key] = true
		table.insert(files, ref)
	end
	local function add_token(token)
		local ref = parse_location_token(token, directory)
		if ref then
			if ref.start_line then
				add_explicit(ref)
			else
				add_file(ref)
			end
		end
	end

	local function parse_text(text)
		if not text or text == "" then
			return
		end
		for target in text:gmatch("%[[^%]]*%]%(([^%)]+)%)") do
			add_token(target)
		end
		for span in text:gmatch("`([^`\n]+)`") do
			add_token(span)
		end
		for p, a, rest in text:gmatch("([%w%._/%~%-]+):(%d+)([%-%d]*)") do
			local resolved = resolve_file(p, directory)
			if resolved then
				local s = tonumber(a)
				local b = rest and rest:match("^%-(%d+)$")
				add_explicit({ path = resolved, start_line = s, end_line = b and tonumber(b) or s })
			end
		end
		for p, rest in text:gmatch("([%w%._/%~%-]+)#([Ll%d%-]+)") do
			local hs, he = parse_hash_rest(rest)
			local resolved = resolve_file(p, directory)
			if resolved and hs then
				add_explicit({ path = resolved, start_line = hs, end_line = he or hs })
			end
		end
		for p in text:gmatch("([%w%._/%~%-]+%.[%a][%w%-]*)") do
			local resolved = resolve_file(p, directory)
			if resolved then
				add_file({ path = resolved })
			end
		end
	end

	local tool_files = {}
	local seen_tool = {}
	local function add_tool_path(value)
		if type(value) ~= "string" then
			return
		end
		local resolved = resolve_file(value, directory)
		if resolved and not seen_tool[resolved] then
			seen_tool[resolved] = true
			table.insert(tool_files, { path = resolved })
		end
	end
	local function scan_tool_input(input)
		if type(input) == "string" then
			local ok, decoded = pcall(vim.json.decode, input)
			input = ok and decoded or nil
		end
		if type(input) ~= "table" then
			return
		end
		for _, key in ipairs({ "path", "filePath", "file_path", "file", "target", "target_file" }) do
			add_tool_path(input[key])
		end
		if type(input.files) == "table" then
			for _, item in ipairs(input.files) do
				if type(item) == "string" then
					add_tool_path(item)
				elseif type(item) == "table" then
					add_tool_path(item.path or item.filePath or item.file)
				end
			end
		end
		if type(input.patchText) == "string" then
			for path in input.patchText:gmatch("%*%*%* [%a]+ File: ([^\n]+)") do
				add_tool_path(path)
			end
		end
	end

	for _, message in ipairs(list) do
		if message.type == "assistant" and ((message.time and message.time.created) or 0) >= prompt_time then
			for _, part in ipairs(message.content or {}) do
				if part.type == "text" then
					parse_text(part.text)
				elseif part.type == "tool" then
					local input = part.state and part.state.input
					scan_tool_input(input)
				end
			end
		end
	end

	local refs = {}
	for _, ref in ipairs(explicit) do
		table.insert(refs, ref)
	end
	for _, ref in ipairs(files) do
		table.insert(refs, ref)
	end
	for _, ref in ipairs(tool_files) do
		table.insert(refs, ref)
	end
	return refs
end

local function clear_ref_highlight()
	if state.ref_buf and vim.api.nvim_buf_is_valid(state.ref_buf) then
		vim.api.nvim_buf_clear_namespace(state.ref_buf, ref_ns, 0, -1)
	end
	state.ref_buf = nil
end

editor_window = function()
	return require("mistcode.nvim_server").editor_window()
end

local function jump_to_ref(ref)
	if not ref or not ref.path or vim.fn.filereadable(ref.path) ~= 1 then
		return
	end
	local win = editor_window()
	clear_ref_highlight()
	vim.api.nvim_set_current_win(win)
	local ok = pcall(vim.cmd, "edit " .. vim.fn.fnameescape(ref.path))
	if not ok then
		return
	end
	local buf = vim.api.nvim_get_current_buf()
	local line_count = vim.api.nvim_buf_line_count(buf)
	local start_line = ref.start_line and math.max(1, math.min(ref.start_line, line_count)) or nil
	local end_line = ref.end_line and math.max(start_line or 1, math.min(ref.end_line, line_count)) or start_line
	if start_line then
		vim.api.nvim_win_set_cursor(win, { start_line, 0 })
		vim.cmd("normal! zvzz")
		for line = start_line, (end_line or start_line) do
			vim.api.nvim_buf_set_extmark(buf, ref_ns, line - 1, 0, {
				line_hl_group = "OpenCodeReference",
				priority = 150,
			})
		end
		state.ref_buf = buf
	else
		vim.cmd("normal! zz")
	end
end

stop_watcher = function()
	local timer = state.watcher
	state.watcher = nil
	if timer then
		pcall(function()
			timer:stop()
		end)
		pcall(function()
			timer:close()
		end)
	end
end

watch_reply = function(session_id, prompt_time, directory, opts)
	opts = opts or {}
	stop_watcher()
	local timer = uv.new_timer()
	state.watcher = timer
	local done = false
	local busy = false
	local idle_polls = 0
	local inactive_streak = 0
	local polls = 0

	local function finish()
		if done then
			return
		end
		done = true
		if state.watcher == timer then
			state.watcher = nil
		end
		pcall(function()
			timer:stop()
		end)
		pcall(function()
			timer:close()
		end)
	end

	local function poll()
		if done or busy then
			return
		end
		local current = state.session
		if not current or current.id ~= session_id then
			finish()
			return
		end
		busy = true
		local messages = fetch_messages(session_id)
		local permissions = fetch_permissions(session_id)
		polls = polls + 1
		if polls == 1 or polls % 6 == 0 then
			merge_session_info(current, fetch_session_info(session_id))
		end
		local active = is_active(session_id)
		busy = false
		if done then
			return
		end
		if not state.session or state.session.id ~= session_id then
			finish()
			return
		end
		current = state.session

		local has_assistant = false
		for _, message in ipairs(messages) do
			if message.type == "assistant" and ((message.time and message.time.created) or 0) >= prompt_time then
				has_assistant = true
				break
			end
		end

		local finished = false
		if active then
			idle_polls = 0
			inactive_streak = 0
		elseif has_assistant then
			inactive_streak = inactive_streak + 1
			finished = inactive_streak >= 2
		elseif idle_polls < 5 then
			idle_polls = idle_polls + 1
		else
			finished = true
		end

		if finished then
			merge_session_info(current, fetch_session_info(session_id))
		end

		page.render(messages, {
			session = current,
			active = not finished,
			permissions = permissions,
		})

		if finished then
			finish()
			if opts.jump ~= false and state.interrupted_session ~= session_id then
				local refs = extract_refs(messages, prompt_time, directory)
				if refs[1] and state.session and state.session.id == session_id then
					jump_to_ref(refs[1])
				end
			end
			if state.interrupted_session == session_id then
				state.interrupted_session = nil
			end
		end
	end

	timer:start(0, 220, function()
		vim.schedule(poll)
	end)
end

local function new_chat(text, context)
	local cwd = project_dir()
	local title = truncate(text, 60)
	local body = {
		location = { directory = cwd },
		title = title,
	}
	if state.model then
		body.model = state.model
	end
	if state.agent then
		body.agent = state.agent
	end

	local created, err = api("post", "/api/session", body)
	if not created or not created.data or not created.data.id then
		notify("Could not create session: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
		return
	end

	local session = {
		id = created.data.id,
		title = created.data.title or title,
		directory = (created.data.location and created.data.location.directory) or cwd,
		model = state.model,
		agent = state.agent,
	}

	local prompt_body = { text = text }
	if context then
		prompt_body.files = { context }
	end
	local sent, send_err = api("post", "/api/session/" .. session.id .. "/prompt", prompt_body)
	if not sent then
		api("delete", "/api/session/" .. session.id)
		notify("Could not send message: " .. tostring(send_err or "unknown error"), vim.log.levels.ERROR)
		return
	end

	open_session(session, { watch = false })
	state.interrupted_session = nil
	local prompt_time = (sent.data and sent.data.time and sent.data.time.created) or (os.time() * 1000)
	watch_reply(session.id, prompt_time, session.directory)
end

local function send_current(text, context)
	if not state.session then
		notify("No active chat. Start a new chat first.", vim.log.levels.WARN)
		return
	end
	local prompt_body = { text = text }
	if context then
		prompt_body.files = { context }
	end
	local sent, err = api("post", "/api/session/" .. state.session.id .. "/prompt", prompt_body)
	if not sent then
		notify("Could not send message: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
		return
	end
	show_panel(false)
	state.interrupted_session = nil
	local prompt_time = (sent.data and sent.data.time and sent.data.time.created) or (os.time() * 1000)
	watch_reply(state.session.id, prompt_time, state.session.directory)
end

local function palette_format(item)
	return {
		{ item.icon .. "  ", "OpenCodePaletteIcon" },
		{ item.label, "OpenCodePaletteLabel" },
		{ "  " .. item.desc, "OpenCodePaletteDesc" },
	}
end

local function palette_picker(opts)
	opts = vim.tbl_extend("force", {
		layout = { preset = "opencode_palette" },
		format = palette_format,
		matcher = { sort_empty = false },
	}, opts)
	return require("snacks").picker.pick(opts)
end

local function resume_session(session)
	local info = api("get", "/api/session/" .. session.id)
	local data = info and info.data or {}
	local resolved = {
		id = session.id,
		title = data.title or session.title,
		directory = (data.location and data.location.directory) or session.directory or project_dir(),
		model = data.model,
		agent = data.agent,
	}
	if data.model then
		state.model = data.model
	end
	if data.agent then
		state.agent = data.agent
		state.agent_name = nil
	end
	open_session(resolved)
end

local function pick_session()
	local cwd = project_dir()
	local sessions, err = list_sessions(cwd)
	if not sessions then
		notify("Could not list sessions: " .. tostring(err), vim.log.levels.ERROR)
		return
	end
	if #sessions == 0 then
		notify("No OpenCode sessions in this project.", vim.log.levels.INFO)
		return
	end

	local items = {}
	for _, session in ipairs(sessions) do
		local title = (session.title and session.title ~= "") and session.title or "(untitled)"
		items[#items + 1] = {
			text = title .. " " .. session.id,
			label = title,
			desc = session.id .. " · " .. time_ago(session.updated),
			icon = "󰑮",
			session = session,
		}
	end

	palette_picker({
		title = "OpenCode sessions",
		items = items,
		confirm = function(picker, item)
			picker:close()
			if item then
				vim.schedule(function()
					resume_session(item.session)
				end)
			end
		end,
	})
end

local function apply_model(model_info, variant)
	local ref = { id = model_info.id, providerID = model_info.providerID }
	if variant and variant ~= "" then
		ref.variant = variant
	end

	local previous = state.model
	state.model = ref
	if state.session then
		local ok, err = api("post", "/api/session/" .. state.session.id .. "/model", { model = ref })
		if not ok then
			state.model = previous
			notify("Could not switch model: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
			return
		end
		state.session.model = ref
		refresh_current()
		notify("Model: " .. model_label(ref))
	else
		notify("Model for next chat: " .. model_label(ref))
	end
end

local function pick_variant(model)
	local variants = model.variants or {}
	local items = {
		{
			text = "default",
			label = "default",
			desc = "Use the model's default variant",
			icon = "󰒓",
		},
	}
	for _, variant in ipairs(variants) do
		items[#items + 1] = {
			text = variant.id,
			label = variant.id,
			desc = "Reasoning / effort variant",
			icon = "󰒓",
		}
	end

	palette_picker({
		title = "Variant · " .. model.providerID .. "/" .. model.id,
		items = items,
		confirm = function(picker, item)
			picker:close()
			if item then
				vim.schedule(function()
					local variant = item.text == "default" and nil or item.text
					apply_model(model, variant)
				end)
			end
		end,
	})
end

local function pick_model()
	local res, err = api("get", "/api/model?" .. encode_location(project_dir()))
	if not res or type(res.data) ~= "table" then
		notify("Could not list models: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
		return
	end

	local items = {}
	for _, model in ipairs(res.data) do
		if model.enabled ~= false and (model.type == nil or model.type == "chat") then
			local current = state.model and state.model.providerID == model.providerID and state.model.id == model.id
			local variants = model.variants or {}
			items[#items + 1] = {
				text = model.providerID .. "/" .. model.id .. " " .. tostring(model.name or ""),
				label = (current and "● " or "") .. model.providerID .. "/" .. model.id,
				desc = tostring(model.name or "") .. (#variants > 0 and (" · " .. #variants .. " variants") or ""),
				icon = "󰧑",
				model = model,
			}
		end
	end

	if #items == 0 then
		notify("No chat models available.", vim.log.levels.WARN)
		return
	end

	palette_picker({
		title = "OpenCode model",
		items = items,
		confirm = function(picker, item)
			picker:close()
			if not item then
				return
			end
			vim.schedule(function()
				if #(item.model.variants or {}) > 0 then
					pick_variant(item.model)
				else
					apply_model(item.model, nil)
				end
			end)
		end,
	})
end

local function apply_agent(id, name)
	local previous_id, previous_name = state.agent, state.agent_name
	state.agent = id
	state.agent_name = name
	if state.session then
		local ok, err = api("post", "/api/session/" .. state.session.id .. "/agent", { agent = id })
		if not ok then
			state.agent, state.agent_name = previous_id, previous_name
			notify("Could not switch agent: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
			return
		end
		state.session.agent = id
		refresh_current()
		notify("Agent: " .. (name or id))
	else
		notify("Agent for next chat: " .. (name or id))
	end
end

local function pick_agent()
	local res, err = api("get", "/api/agent?" .. encode_location(project_dir()))
	if not res or type(res.data) ~= "table" then
		notify("Could not list agents: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
		return
	end

	local items = {}
	for _, agent in ipairs(res.data) do
		if agent.hidden ~= true and (agent.mode == "primary" or agent.mode == "all") then
			local current = state.agent == agent.id
			items[#items + 1] = {
				text = agent.id .. " " .. tostring(agent.name or "") .. " " .. tostring(agent.description or ""),
				label = (current and "● " or "") .. (agent.name or agent.id),
				desc = tostring(agent.id) .. (agent.description and (" · " .. truncate(agent.description, 56)) or ""),
				icon = "󰚩",
				agent = agent,
			}
		end
	end

	if #items == 0 then
		notify("No primary agents available.", vim.log.levels.WARN)
		return
	end

	palette_picker({
		title = "OpenCode agent",
		items = items,
		confirm = function(picker, item)
			picker:close()
			if item then
				vim.schedule(function()
					apply_agent(item.agent.id, item.agent.name)
				end)
			end
		end,
	})
end

local function new_chat_prompt()
	local context = current_context()
	prompt_text("New chat", function(text)
		new_chat(text, context)
	end, { context = context, draft_key = "new:" .. project_dir() })
end

local function send_prompt()
	if not state.session then
		notify("No active chat. Start a new chat first.", vim.log.levels.WARN)
		return
	end
	local context = current_context()
	prompt_text("Send to " .. truncate(state.session.title or "OpenCode", 30), function(text)
		send_current(text, context)
	end, { context = context, draft_key = "send:" .. state.session.id })
end

local function dispatch(action)
	if action == "new_chat" then
		new_chat_prompt()
	elseif action == "resume" then
		pick_session()
	elseif action == "send" then
		send_prompt()
	elseif action == "model" then
		pick_model()
	elseif action == "agent" then
		pick_agent()
	elseif action == "diff" then
		M.show_diff()
	elseif action == "toggle" then
		toggle_panel()
	end
end

function M.palette_items()
	local panel_visible = page.visible()
	return {
		{
			text = "opencode New chat start a new conversation first message",
			label = "New chat",
			desc = "OpenCode · send a first message and open the chat panel",
			icon = "󰝉",
			action = "new_chat",
		},
		{
			text = "opencode Resume session continue recent chat",
			label = "Resume session",
			desc = "OpenCode · open a recent session in this project",
			icon = "󰑮",
			action = "resume",
		},
		{
			text = "opencode Send to current chat message",
			label = "Send to current chat",
			desc = "OpenCode · "
				.. (
					state.session and (truncate(state.session.title or state.session.id, 44))
					or "no active chat"
				),
			icon = "󰒊",
			action = "send",
		},
		{
			text = "opencode Session changes diff files modified",
			label = "Session changes",
			desc = "OpenCode · "
				.. (state.session and "review files changed in this chat" or "no active chat"),
			icon = "󰊢",
			action = "diff",
		},
		{
			text = "opencode Switch model choose llm",
			label = "Switch model",
			desc = "OpenCode · " .. model_label(state.model),
			icon = "󰧑",
			action = "model",
		},
		{
			text = "opencode Switch agent mode",
			label = "Switch agent",
			desc = "OpenCode · " .. (state.agent_name or state.agent or "server default"),
			icon = "󰚩",
			action = "agent",
		},
		{
			text = "opencode Toggle side panel show hide chat",
			label = "Toggle side panel",
			desc = "OpenCode · "
				.. (panel_visible and "hide the chat panel" or "show the chat panel"),
			icon = "󰍹",
			action = "toggle",
		},
	}
end

function M.dispatch_action(action)
	dispatch(action)
end

function M.palette()
	require("mistcode.command_palette").open()
end

function M.toggle()
	toggle_panel()
end

--- Compose a message to the current chat from the side page.
function M.compose()
	send_prompt()
end

function M.new_chat_prompt()
	new_chat_prompt()
end

function M.pick_session()
	pick_session()
end

function M.pick_model()
	pick_model()
end

function M.pick_agent()
	pick_agent()
end

function M.refresh()
	refresh_current()
end

--- Stop the current run.
function M.interrupt()
	if not state.session then
		notify("No active chat.", vim.log.levels.WARN)
		return
	end
	local id = state.session.id
	local res, err = api("post", "/api/session/" .. id .. "/interrupt")
	if not res then
		notify("Could not stop the run: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
		return
	end
	state.interrupted_session = id
	if res.interrupted == false then
		notify("Nothing is running right now.")
	end
	refresh_current()
end

--- Answer a permission request from the side page.
function M.reply_permission(request, decision)
	if not request or not request.id or not state.session or not decision then
		return
	end
	if state.permission_busy then
		return
	end
	local sid = state.session.id
	state.permission_busy = true
	local ok, err = api(
		"post",
		"/api/session/" .. sid .. "/permission/" .. request.id .. "/reply",
		{ decision = decision }
	)
	state.permission_busy = false
	if not ok then
		notify("Could not answer the permission: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
		return
	end
	local label = decision == "once" and "Allowed once"
		or decision == "always" and "Always allowed"
		or "Rejected"
	notify(label .. (request.action and (" · " .. tostring(request.action)) or ""))
	refresh_current()
end

--- Show the files changed during this session with their patches.
function M.show_diff()
	if not state.session then
		notify("No active chat. Start a new chat first.", vim.log.levels.WARN)
		return
	end
	local session = state.session
	local res, err = api("get", "/api/session/" .. session.id .. "/diff")
	if not res or type(res.data) ~= "table" then
		notify("Could not load session changes: " .. tostring(err or "unknown error"), vim.log.levels.ERROR)
		return
	end
	if #res.data == 0 then
		notify("No file changes in this session.", vim.log.levels.INFO)
		return
	end
	local directory = session.directory or project_dir()
	local items = {}
	for _, item in ipairs(res.data) do
		local display = item.file
		if directory and display and display:sub(1, 1) == "/" then
			local prefix = vim.fs.normalize(directory):gsub("/$", "") .. "/"
			local normalized = vim.fs.normalize(display)
			if normalized:sub(1, #prefix) == prefix then
				display = normalized:sub(#prefix + 1)
			end
		end
		local icon = item.status == "added" and "󰐕" or item.status == "deleted" and "󰆴" or "󰏫"
		items[#items + 1] = {
			text = tostring(display) .. " " .. tostring(item.status or ""),
			label = tostring(display),
			desc = string.format("%s · +%d −%d", tostring(item.status or "modified"), item.additions or 0, item.deletions or 0),
			icon = icon,
			file = item.file,
			preview = {
				text = (item.patch and item.patch ~= "") and item.patch or "No patch available",
				ft = "diff",
			},
		}
	end
	require("snacks").picker.pick({
		title = "Session changes",
		items = items,
		layout = { preset = "mistcode" },
		preview = "preview",
		format = function(item)
			return {
				{ item.icon .. "  ", "OpenCodePaletteIcon" },
				{ item.label or item.text, "OpenCodePaletteLabel" },
				{ "  " .. (item.desc or ""), "OpenCodePaletteDesc" },
			}
		end,
		confirm = function(picker, item)
			picker:close()
			if not item then
				return
			end
			local path = resolve_file(item.file, directory)
			if path then
				vim.schedule(function()
					jump_to_ref({ path = path })
				end)
			else
				notify("File no longer exists: " .. tostring(item.file), vim.log.levels.WARN)
			end
		end,
	})
end

--- Open a file reference from the side page.
function M.open_ref(link)
	jump_to_ref(link)
end

--- Open a file in the user's working Neovim window. Called by `nvim-open` over RPC.
---@param path_b64 string base64-encoded absolute path
---@param start_line? integer
---@param end_line? integer
---@return string
function M.open_path_b64(path_b64, start_line, end_line)
	local ok, path = pcall(vim.base64.decode, path_b64)
	if not ok or type(path) ~= "string" or vim.fn.filereadable(path) ~= 1 then
		return "error: file not readable"
	end
	local s = tonumber(start_line)
	local e = tonumber(end_line)
	if s and s < 1 then
		s = nil
	end
	if e and e < 1 then
		e = nil
	end
	if s and not e then
		e = s
	end
	jump_to_ref({ path = path, start_line = s, end_line = e })
	return "ok"
end

-- Exposed for direct testing / scripting.
M.new_chat = new_chat
M.send_current = send_current
M._state = state
M._page = page
M._extract_refs = extract_refs
M._jump_to_ref = jump_to_ref

page.setup()

vim.api.nvim_create_autocmd("VimLeavePre", {
	group = vim.api.nvim_create_augroup("mistcode.opencode", { clear = true }),
	callback = stop_watcher,
})

return M
