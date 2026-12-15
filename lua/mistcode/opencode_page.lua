-- Mistcode-styled side page for an OpenCode session.
--
-- Read-only transcript in a right-hand split: user messages, assistant
-- markdown (with syntax-highlighted code blocks, tables and clickable file
-- references), collapsible reasoning, expandable tool rows, and pending
-- permission prompts. OpenCode's HTTP API supplies the data; keymaps call into
-- mistcode.opencode for actions.

local M = {}

local ns = vim.api.nvim_create_namespace("mistcode.opencode.page")

local state = {
	win = nil,
	buf = nil,
	session = nil,
	links = {}, -- lnum -> { path, start_line?, end_line? } | { permission, decision } | { url }
	toggles = {}, -- lnum -> toggle id
	expanded = {}, -- toggle id -> true
	follow = true,
	rendering = false,
	last_messages = nil,
	last_opts = nil,
	help_win = nil,
}

-- Helpers ---------------------------------------------------------------------

local function truncate(text, width)
	text = vim.trim((text or ""):gsub("%s+", " "))
	if #text <= width then
		return text
	end
	return text:sub(1, width - 1) .. "…"
end

local function display_path(path, directory)
	if not path or path == "" then
		return ""
	end
	if path:sub(1, 1) ~= "/" and directory then
		path = directory .. "/" .. path
	end
	local normalized = vim.fs.normalize(path)
	if directory then
		local dir = vim.fs.normalize(directory):gsub("/$", "")
		if normalized:sub(1, #dir + 1) == dir .. "/" then
			return normalized:sub(#dir + 2)
		end
	end
	return normalized
end

local function panel_width()
	local cols = vim.o.columns
	return math.max(56, math.min(math.floor(cols * 0.45), cols - 40))
end

local function redraw_winbar()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		pcall(vim.cmd, "redrawstatus")
		if vim.api.nvim__redraw then
			pcall(vim.api.nvim__redraw, { win = state.win, flush = true })
		end
	end
end

local function split_lines(text)
	local out = {}
	for line in ((text or "") .. "\n"):gmatch("(.-)\n") do
		out[#out + 1] = line:gsub("\r$", "")
	end
	return out
end

local function format_time(ms)
	if type(ms) ~= "number" or ms <= 0 then
		return nil
	end
	return os.date("%H:%M", math.floor(ms / 1000))
end

local function format_ms(ms)
	if type(ms) ~= "number" or ms <= 0 then
		return nil
	end
	if ms >= 60000 then
		return string.format("%dm%02ds", math.floor(ms / 60000), math.floor((ms % 60000) / 1000))
	end
	if ms >= 1000 then
		return string.format("%.1fs", ms / 1000)
	end
	return string.format("%dms", math.floor(ms))
end

local function format_tokens(count)
	if type(count) ~= "number" or count <= 0 then
		return nil
	end
	if count >= 1000000 then
		return string.format("%.1fM", count / 1000000)
	end
	if count >= 1000 then
		if count >= 100000 then
			return string.format("%.0fk", count / 1000)
		end
		return string.format("%.1fk", count / 1000)
	end
	return tostring(math.floor(count))
end

local function format_cost(cost)
	cost = tonumber(cost)
	if not cost or cost <= 0 then
		return nil
	end
	if cost >= 1 then
		return string.format("$%.2f", cost)
	end
	return string.format("$%.3f", cost)
end

local function model_short(model)
	if type(model) ~= "table" or not model.id then
		return nil
	end
	local label = tostring(model.id)
	if model.variant and model.variant ~= "" and model.variant ~= "default" then
		label = label .. ":" .. tostring(model.variant)
	end
	return truncate(label, 22)
end

local function build_meta(session, messages)
	local parts = {}
	if session then
		local model = model_short(session.model)
		if model then
			parts[#parts + 1] = model
		end
		if session.agent and session.agent ~= "" then
			parts[#parts + 1] = truncate(tostring(session.agent), 10)
		end
		local tokens = session.tokens
		local cost = session.cost
		if type(tokens) ~= "table" or tokens.input == nil then
			local input, output, reasoning = 0, 0, 0
			for _, message in ipairs(messages or {}) do
				if message.type == "assistant" and type(message.tokens) == "table" then
					input = input + (message.tokens.input or 0)
					output = output + (message.tokens.output or 0)
					reasoning = reasoning + (message.tokens.reasoning or 0)
				end
			end
			tokens = { input = input, output = output, reasoning = reasoning }
		end
		if cost == nil then
			local total = 0
			for _, message in ipairs(messages or {}) do
				if message.type == "assistant" and type(message.cost) == "number" then
					total = total + message.cost
				end
			end
			cost = total
		end
		local total_tokens = 0
		if type(tokens) == "table" then
			total_tokens = (tokens.input or 0) + (tokens.output or 0) + (tokens.reasoning or 0)
		end
		if total_tokens == 0 then
			for _, message in ipairs(messages or {}) do
				if message.type == "assistant" and type(message.tokens) == "table" then
					total_tokens = total_tokens
						+ (message.tokens.input or 0)
						+ (message.tokens.output or 0)
						+ (message.tokens.reasoning or 0)
				end
			end
		end
		local label = format_tokens(total_tokens)
		if label then
			parts[#parts + 1] = label .. " tok"
		end
		if not cost or cost <= 0 then
			local total_cost = 0
			for _, message in ipairs(messages or {}) do
				if message.type == "assistant" and type(message.cost) == "number" then
					total_cost = total_cost + message.cost
				end
			end
			if total_cost > 0 then
				cost = total_cost
			end
		end
		local cost_label = format_cost(cost)
		if cost_label then
			parts[#parts + 1] = cost_label
		end
	end
	return table.concat(parts, "  ·  ")
end

local function add_mark(marks, col, end_col, group, priority)
	if group and end_col > col then
		marks[#marks + 1] = { col = col, end_col = end_col, group = group, priority = priority }
	end
end

local function plain_inline(text)
	text = tostring(text or "")
	text = text:gsub("%[([^%]]+)%]%([^%)]+%)", "%1")
	text = text:gsub("`([^`]+)`", "%1")
	text = text:gsub("%*%*(.-)%*%*", "%1")
	text = text:gsub("~~(.-)~~", "%1")
	text = text:gsub("%*([^%*%s][^%*]-)%*", "%1")
	return text
end

local function parse_inline(text, start_col, marks)
	local out = {}
	local col = start_col
	local i = 1
	local len = #text
	local function append(s)
		out[#out + 1] = s
		col = col + #s
	end
	while i <= len do
		local rest = text:sub(i)
		local code = rest:match("^`([^`\n]+)`")
		if code then
			local s = col
			append(code)
			add_mark(marks, s, col, "OpenCodeInlineCode", 212)
			i = i + #code + 2
		else
			local bold = rest:match("^%*%*(.-)%*%*")
			local strike = rest:match("^~~(.-)~~")
			local link_label, link_target = rest:match("^%[([^%]]+)%]%(([^%)]+)%)")
			local url = rest:match("^https?://[%w%._~:/?#%[%]@!$&'%(%)%*%+,;=%-]+")
			local italic = rest:match("^%*([^%*%s][^%*]-)%*")
			if not italic then
				local candidate = rest:match("^_([^_%s][^_]-)_")
				if candidate and (i == 1 or not text:sub(i - 1, i - 1):match("%w")) then
					italic = candidate
				end
			end
			if bold and bold ~= "" then
				local s = col
				append(bold)
				add_mark(marks, s, col, "OpenCodeMarkdownBold", 208)
				i = i + #bold + 4
			elseif strike and strike ~= "" then
				local s = col
				append(strike)
				add_mark(marks, s, col, "OpenCodeMarkdownStrike", 208)
				i = i + #strike + 4
			elseif link_label then
				local s = col
				append(link_label)
				add_mark(marks, s, col, "OpenCodeMarkdownLink", 216)
				i = i + #link_label + #link_target + 4
			elseif url then
				local s = col
				append(url)
				add_mark(marks, s, col, "OpenCodeMarkdownLink", 216)
				i = i + #url
			elseif italic and italic ~= "" then
				local s = col
				append(italic)
				add_mark(marks, s, col, "OpenCodeMarkdownItalic", 208)
				i = i + #italic + 2
			else
				append(rest:sub(1, 1))
				i = i + 1
			end
		end
	end
	return table.concat(out)
end

-- Code block syntax highlighting via treesitter string parsers ---------------

local code_cache = {}
local lang_aliases = {
	rs = "rust",
	sh = "bash",
	shell = "bash",
	zsh = "bash",
	ts = "typescript",
	tsx = "tsx",
	js = "javascript",
	jsx = "javascript",
	py = "python",
	rb = "ruby",
	yml = "yaml",
	md = "markdown",
	kt = "kotlin",
	kts = "kotlin",
	cs = "csharp",
	csx = "csharp",
	jsonc = "json",
	html = "html",
	vue = "vue",
	svelte = "svelte",
	astro = "astro",
	txt = "",
	text = "",
	plaintext = "",
}

local function highlight_code(lang, code)
	local key = tostring(lang) .. "\0" .. code
	local cached = code_cache[key]
	if cached then
		return cached
	end
	local result = {}
	local l = (lang or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	l = lang_aliases[l] or l
	if l ~= "" and vim.treesitter and vim.treesitter.get_string_parser then
		local source = code .. "\n"
		local ok, parser = pcall(vim.treesitter.get_string_parser, source, l)
		if ok and parser then
			local ok2, trees = pcall(parser.parse, parser)
			local tree = ok2 and trees and trees[1]
			if tree then
				local okq, query = pcall(vim.treesitter.query.get, l, "highlights")
				if okq and query then
					pcall(function()
						for id, node in query:iter_captures(tree:root(), source, 0, -1) do
							local name = query.captures[id]
							if
								name
								and not name:match("^spell")
								and not name:match("^conceal")
								and not name:match("^nospell")
							then
								local sr, sc, er, ec = node:range()
								result[#result + 1] = {
									row = sr,
									col = sc,
									end_row = er,
									end_col = ec,
									group = "@" .. name,
								}
							end
						end
					end)
				end
			end
		end
	end
	if #code_cache > 150 then
		code_cache = {}
	end
	code_cache[key] = result
	return result
end

-- File reference resolution ---------------------------------------------------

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
		if vim.fn.filereadable(path) == 1 then
			return vim.fs.normalize(path)
		end
	end
	if candidate:sub(1, 1) == "/" then
		return check(candidate)
	end
	if candidate:sub(1, 2) == "~/" then
		return check(vim.fn.expand(candidate))
	end
	return check((directory or vim.fn.getcwd()) .. "/" .. candidate) or check(vim.fn.getcwd() .. "/" .. candidate)
end

local function mark_file_refs(text, lnum, marks, links, directory)
	local init = 1
	local function add_ref(s, e, path, hs, he)
		add_mark(marks, s - 1, e, "OpenCodeMarkdownLink", 220)
		marks[#marks].lnum = lnum
		if not links[lnum] then
			links[lnum] = { path = path, start_line = hs, end_line = he }
		end
	end
	while true do
		local s, e, p, a, rest = text:find("([%w%._/%~%-]+):(%d+)([%-%d]*)", init)
		if not s then
			break
		end
		local path = resolve_file(p, directory)
		if path then
			local hs = tonumber(a)
			local he = hs
			local range = rest and rest:match("^%-(%d+)$")
			if range then
				he = tonumber(range)
			end
			add_ref(s, e, path, hs, he)
		end
		init = e + 1
	end
	init = 1
	while true do
		local s, e, p, rest = text:find("([%w%._/%~%-]+)#([Ll%d%-]+)", init)
		if not s then
			break
		end
		local clean = rest:gsub("[Ll]", "")
		local a, b = clean:match("^(%d+)%-(%d+)$")
		if not a then
			a = clean:match("^(%d+)$")
			b = a
		end
		local path = resolve_file(p, directory)
		if path and a then
			add_ref(s, e, path, tonumber(a), tonumber(b))
		end
		init = e + 1
	end
	init = 1
	while true do
		local s, e, p = text:find("([%w%._/%~%-]+%.[%a][%w%-]*)", init)
		if not s then
			break
		end
		if not links[lnum] then
			local path = resolve_file(p, directory)
			if path then
				add_mark(marks, s - 1, e, "OpenCodeMarkdownLink", 220)
				marks[#marks].lnum = lnum
				links[lnum] = { path = path }
			end
		end
		init = e + 1
	end
	init = 1
	while true do
		local s, e, url = text:find("(https?://[%w%._~:/?#%[%]@!$&'%(%)%*%+,;=%-]+)", init)
		if not s then
			break
		end
		if not links[lnum] then
			add_mark(marks, s - 1, e, "OpenCodeMarkdownLink", 220)
			marks[#marks].lnum = lnum
			links[lnum] = { url = url }
		end
		init = e + 1
	end
end

-- Tool summaries --------------------------------------------------------------

local function tool_info(name, input, directory)
	name = tostring(name or "tool")
	if type(input) ~= "table" then
		input = {}
	end
	local path = input.path or input.filePath or input.file_path or input.file
	local summary = ""
	local link = nil

	if name == "read" or name == "write" or name == "edit" then
		summary = path and display_path(path, directory) or ""
		local abs = path and resolve_file(path, directory)
		if abs then
			link = { path = abs }
		end
		if name == "read" and type(input.offset) == "number" and type(input.limit) == "number" then
			local first = input.offset + 1
			summary = summary .. ":" .. first .. "-" .. (first + input.limit - 1)
			if link then
				link.start_line = first
				link.end_line = first + input.limit - 1
			end
		end
	elseif name == "shell" or name == "bash" then
		summary = truncate(tostring(input.command or input.cmd or ""), 90)
	elseif name == "grep" then
		local pattern = tostring(input.pattern or "")
		local where = path and display_path(path, directory) or ""
		summary = "“" .. pattern .. "”" .. (where ~= "" and (" in " .. where) or "")
		local abs = path and resolve_file(path, directory)
		if abs then
			link = { path = abs }
		end
	elseif name == "glob" then
		summary = tostring(input.pattern or "")
		if path and path ~= "" then
			summary = summary .. " in " .. display_path(path, directory)
		end
	elseif name == "todowrite" then
		local todos = type(input.todos) == "table" and input.todos or {}
		local done = 0
		for _, todo in ipairs(todos) do
			if type(todo) == "table" and todo.status == "completed" then
				done = done + 1
			end
		end
		summary = done .. "/" .. #todos .. " completed"
	elseif name == "skill" then
		summary = tostring(input.id or "")
	elseif name == "execute" then
		summary = truncate(tostring(input.code or ""):gsub("\n", " "), 80)
	elseif name == "patch" or name == "apply_patch" then
		path = input.path or input.filePath
		if not path and type(input.patchText) == "string" then
			path = input.patchText:match("%*%*%* [%a]+ File: ([^\n]+)")
		end
		summary = path and display_path(path, directory) or "patch"
		local abs = path and resolve_file(path, directory)
		if abs then
			link = { path = abs }
		end
	else
		for _, key in ipairs({ "path", "filePath", "command", "pattern", "query", "url", "name" }) do
			if type(input[key]) == "string" and input[key] ~= "" then
				summary = truncate(input[key], 80)
				break
			end
		end
		local abs = path and resolve_file(path, directory)
		if abs then
			link = { path = abs }
		end
	end

	return summary, link
end

local function tool_details(part)
	local st = part.state or {}
	local lines = {}
	local diff = nil
	local error_text = nil
	if st.status == "error" then
		if type(st.error) == "table" then
			error_text = st.error.message or st.error.type
		elseif type(st.error) == "string" then
			error_text = st.error
		end
		if error_text then
			lines[#lines + 1] = "error: " .. tostring(error_text)
		end
	end
	if st.metadata and type(st.metadata.diff) == "string" and st.metadata.diff ~= "" then
		diff = st.metadata.diff
	elseif st.metadata and type(st.metadata.patch) == "string" and st.metadata.patch ~= "" then
		diff = st.metadata.patch
	end
	if not diff and type(st.content) == "table" then
		for _, item in ipairs(st.content) do
			if type(item) == "table" then
				if type(item.text) == "string" and item.text ~= "" then
					for _, line in ipairs(split_lines(item.text)) do
						lines[#lines + 1] = line
					end
				elseif item.type then
					lines[#lines + 1] = "[" .. tostring(item.type) .. " content]"
				end
			elseif type(item) == "string" then
				lines[#lines + 1] = item
			end
		end
	end
	if diff then
		local diff_lines = split_lines(diff)
		while #diff_lines > 0 and diff_lines[#diff_lines] == "" do
			table.remove(diff_lines)
		end
		return { lines = diff_lines, diff = true, error = error_text }
	end
	while #lines > 0 and vim.trim(lines[#lines]) == "" do
		table.remove(lines)
	end
	return { lines = lines, diff = false, error = error_text }
end

-- Transcript renderer ---------------------------------------------------------

local function render_messages(messages, opts)
	local lines = {}
	local line_hl = {}
	local marks = {}
	local links = {}
	local toggles = {}
	local code_blocks = {}
	local directory = (opts.session and opts.session.directory) or vim.fn.getcwd()

	local function is_blank()
		return #lines == 0 or lines[#lines] == ""
	end

	local function add(text, o)
		o = o or {}
		lines[#lines + 1] = text or ""
		local lnum = #lines
		if o.hl then
			line_hl[#line_hl + 1] = { lnum = lnum, group = o.hl }
		end
		if o.marks then
			for _, mark in ipairs(o.marks) do
				mark.lnum = lnum
				marks[#marks + 1] = mark
			end
		end
		if o.link then
			links[lnum] = o.link
		end
		if o.toggle then
			toggles[lnum] = o.toggle
		end
		if o.refs then
			mark_file_refs(lines[lnum], lnum, marks, links, directory)
		end
		return lnum
	end

	local function blank()
		if #lines > 0 and lines[#lines] ~= "" then
			add("", nil)
		end
	end

	local function table_cells(line)
		local s = vim.trim(line)
		if s:sub(1, 1) == "|" then
			s = s:sub(2)
		end
		if s:sub(-1) == "|" then
			s = s:sub(1, -2)
		end
		local cells = {}
		local cur = {}
		local escaped = false
		for i = 1, #s do
			local ch = s:sub(i, i)
			if ch == "|" and not escaped then
				cells[#cells + 1] = vim.trim(table.concat(cur))
				cur = {}
				escaped = false
			else
				cur[#cur + 1] = ch
				if ch == "\\" then
					escaped = not escaped
				else
					escaped = false
				end
			end
		end
		cells[#cells + 1] = vim.trim(table.concat(cur))
		return cells
	end

	local function is_table_separator(line)
		if not line:find("%-") or not line:find("|") then
			return false
		end
		return (line:gsub("[|:%s%-]", "")) == ""
	end

	local function render_table(header_cells, sep_cells, rows)
		blank()
		local align = {}
		for i, cell in ipairs(sep_cells) do
			local c = vim.trim(cell)
			if c:sub(1, 1) == ":" and c:sub(-1) == ":" then
				align[i] = "center"
			elseif c:sub(-1) == ":" then
				align[i] = "right"
			else
				align[i] = "left"
			end
		end
		local ncols = #header_cells
		local widths = {}
		local header_plain = {}
		for i = 1, ncols do
			header_plain[i] = plain_inline(header_cells[i] or "")
			widths[i] = math.max(3, vim.fn.strdisplaywidth(header_plain[i]))
		end
		local body_rows = {}
		for _, row in ipairs(rows) do
			local cells = {}
			for i = 1, ncols do
				cells[i] = plain_inline(row[i] or "")
				widths[i] = math.max(widths[i], vim.fn.strdisplaywidth(cells[i]))
			end
			body_rows[#body_rows + 1] = cells
		end

		local function border(left, mid, right)
			local text = "  " .. left
			local mlist = {}
			add_mark(mlist, 2, #text, "OpenCodeTableBorder", 205)
			for i = 1, ncols do
				local seg_start = #text
				text = text .. string.rep("─", widths[i] + 2)
				add_mark(mlist, seg_start, #text, "OpenCodeTableBorder", 205)
				local sep_col = #text
				text = text .. (i < ncols and mid or right)
				add_mark(mlist, sep_col, #text, "OpenCodeTableBorder", 205)
			end
			add(text, { marks = mlist, refs = false })
		end

		local function row_line(cells, is_header)
			local text = "  │"
			local mlist = {}
			add_mark(mlist, 2, 5, "OpenCodeTableBorder", 205)
			for i = 1, ncols do
				local cell = cells[i] or ""
				local gap = math.max(0, widths[i] - vim.fn.strdisplaywidth(cell))
				local left_pad, right_pad = 0, gap
				local a = align[i] or "left"
				if a == "right" then
					left_pad, right_pad = gap, 0
				elseif a == "center" then
					left_pad = math.floor(gap / 2)
					right_pad = gap - left_pad
				end
				local seg = " " .. string.rep(" ", left_pad) .. cell .. string.rep(" ", right_pad) .. " "
				local start_col = #text + 1 + left_pad
				text = text .. seg
				if is_header then
					add_mark(mlist, start_col, start_col + #cell, "OpenCodeTableHeader", 221)
				end
				local sep_col = #text
				text = text .. "│"
				add_mark(mlist, sep_col, #text, "OpenCodeTableBorder", 205)
			end
			add(text, { refs = false, marks = mlist })
		end

		border("┌", "┬", "┐")
		row_line(header_plain, true)
		border("├", "┼", "┤")
		for _, cells in ipairs(body_rows) do
			row_line(cells, false)
		end
		border("└", "┴", "┘")
		blank()
	end

	local function render_markdown(text, base_hl)
		local raw_lines = split_lines(text)
		local i = 1
		while i <= #raw_lines do
			local line = raw_lines[i]
			local fence, lang = line:match("^%s*(```+)([%w%+%-_%.]*)%s*$")
			if not fence then
				fence, lang = line:match("^%s*(~~~+)([%w%+%-_%.]*)%s*$")
			end
			if fence then
				local fchar = (fence:sub(1, 1) == "`") and "`" or "~"
				local code_lines = {}
				local j = i + 1
				while j <= #raw_lines do
					if raw_lines[j]:match("^%s*" .. fchar .. "+%s*$") then
						break
					end
					code_lines[#code_lines + 1] = raw_lines[j]
					j = j + 1
				end
				blank()
				local lang_label = (lang and lang ~= "") and lang or "code"
				local top = "  ╭─ " .. lang_label
				add(top, {
					marks = {
						{ col = 2, end_col = 5, group = "OpenCodeCodeBorder", priority = 205 },
						{ col = 5, end_col = 8, group = "OpenCodeCodeBorder", priority = 205 },
						{ col = 9, end_col = #top, group = "OpenCodeCodeLang", priority = 205 },
					},
					refs = false,
				})
				local base_lnum = #lines + 1
				for _, cl in ipairs(code_lines) do
					add("  │ " .. cl, {
						hl = "OpenCodeCodeBlock",
						marks = { { col = 2, end_col = 5, group = "OpenCodeCodeBorder", priority = 205 } },
						refs = false,
					})
				end
				code_blocks[#code_blocks + 1] = {
					lang = lang_label,
					code = table.concat(code_lines, "\n"),
					base_lnum = base_lnum,
					prefix_len = #"  │ ",
				}
				local bottom = "  ╰─"
				add(bottom, {
					marks = {
						{ col = 2, end_col = 5, group = "OpenCodeCodeBorder", priority = 205 },
						{ col = 5, end_col = 8, group = "OpenCodeCodeBorder", priority = 205 },
					},
					refs = false,
				})
				blank()
				i = j + 1
			elseif
				i < #raw_lines
				and line:find("|")
				and is_table_separator(raw_lines[i + 1])
			then
				local header_cells = table_cells(line)
				local sep_cells = table_cells(raw_lines[i + 1])
				local rows = {}
				local j = i + 2
				while j <= #raw_lines and raw_lines[j]:find("|") and not raw_lines[j]:match("^%s*$") do
					rows[#rows + 1] = table_cells(raw_lines[j])
					j = j + 1
				end
				render_table(header_cells, sep_cells, rows)
				i = j
			else
				local hashes, heading = line:match("^%s*(#+)%s+(.*)$")
				local quote = line:match("^%s*>%s?(.*)$")
				local rule = line:match("^%s*[%-%*_][%-%*_][%-%*_]+%s*$")
				if hashes then
					if #lines > 0 and not is_blank() then
						blank()
					end
					local prefix = "  "
					local im = {}
					local parsed = parse_inline(heading, #prefix, im)
					add_mark(im, #prefix, #prefix + #parsed, "OpenCodeMarkdownHeading", 204)
					add(prefix .. parsed, { hl = base_hl, marks = im, refs = true })
				elseif rule then
					local bar = string.rep("─", 36)
					add("  " .. bar, {
						marks = { { col = 2, end_col = 2 + #bar, group = "OpenCodeDivider", priority = 205 } },
						refs = false,
					})
				elseif quote then
					local prefix = "  │ "
					local im = {}
					add_mark(im, 2, 5, "OpenCodeMarkdownBullet", 205)
					local parsed = parse_inline(quote, #prefix, im)
					add_mark(im, #prefix, #prefix + #parsed, "OpenCodeMarkdownQuote", 204)
					add(prefix .. parsed, { hl = base_hl, marks = im, refs = true })
				elseif line:match("^%s*$") then
					blank()
				else
					local indent, marker, body = line:match("^([ \t]*)([%-%*+])%s+(.*)$")
					local num_indent, num, num_body = line:match("^([ \t]*)(%d+[%.%)])%s+(.*)$")
					if body then
						local check, rest = body:match("^%[([ xX])%]%s+(.*)$")
						if check then
							local checked = check == "x" or check == "X"
							local box = checked and "☑" or "☐"
							local group = checked and "OpenCodeToolDone" or "OpenCodeMuted"
							local prefix = "  " .. indent .. box .. "  "
							local im = {}
							local box_col = 2 + #indent
							add_mark(im, box_col, box_col + #box, group, 205)
							local parsed = parse_inline(rest, #prefix, im)
							add(prefix .. parsed, { hl = base_hl, marks = im, refs = true })
						else
							local prefix = "  " .. indent .. "•  "
							local im = {}
							local bullet_col = 2 + #indent
							add_mark(im, bullet_col, bullet_col + #"•", "OpenCodeMarkdownBullet", 205)
							local parsed = parse_inline(body, #prefix, im)
							add(prefix .. parsed, { hl = base_hl, marks = im, refs = true })
						end
					elseif num_body then
						local prefix = "  " .. num_indent .. num .. " "
						local im = {}
						local num_col = 2 + #num_indent
						add_mark(im, num_col, num_col + #num, "OpenCodeMarkdownBullet", 205)
						local parsed = parse_inline(num_body, #prefix, im)
						add(prefix .. parsed, { hl = base_hl, marks = im, refs = true })
					else
						local prefix = "  "
						local im = {}
						local parsed = parse_inline(line, #prefix, im)
						add(prefix .. parsed, { hl = base_hl, marks = im, refs = true })
					end
				end
				i = i + 1
			end
		end
	end

	local function render_reasoning(part, message, index)
		local id = tostring(message.id or "m") .. ":r" .. tostring(index)
		local expanded = state.expanded[id] == true
		local text_lines = split_lines(part.text or "")
		while #text_lines > 0 and text_lines[#text_lines] == "" do
			table.remove(text_lines)
		end
		local info = {}
		if part.time and part.time.created and part.time.completed then
			local elapsed = format_ms(part.time.completed - part.time.created)
			if elapsed then
				info[#info + 1] = elapsed
			end
		end
		info[#info + 1] = tostring(#text_lines) .. (#text_lines == 1 and " line" or " lines")
		local arrow = expanded and "▾" or "▸"
		local label = "  " .. arrow .. " Thinking  ·  " .. table.concat(info, " · ")
		local mlist = {}
		add_mark(mlist, 2, 2 + #arrow, "OpenCodeMuted", 206)
		add_mark(mlist, 2 + #arrow + 1, #label, "OpenCodeReasoningLabel", 206)
		add(label, { marks = mlist, toggle = id, refs = false })
		if expanded then
			for _, rl in ipairs(text_lines) do
				if rl == "" then
					add("  ", { refs = false })
				else
					local prefix = "    "
					add(prefix .. rl, {
						marks = { { col = #prefix, end_col = #prefix + #rl, group = "OpenCodeReasoning", priority = 206 } },
						refs = false,
					})
				end
			end
		end
	end

	local function render_details(details)
		local max_lines = 40
		local total = #details.lines
		local shown = math.min(total, max_lines)
		for i = 1, shown do
			local raw = details.lines[i]
			local text = "    " .. raw:gsub("\t", "  ")
			local o = { refs = false, marks = {} }
			if details.diff then
				if raw:match("^diff ") or raw:match("^%-%-%- ") or raw:match("^%+%+%+ ") or raw:match("^Index: ") then
					o.hl = "OpenCodeDiffFile"
				elseif raw:match("^@@") then
					o.hl = "OpenCodeDiffHunk"
				elseif raw:sub(1, 1) == "+" then
					o.hl = "OpenCodeDiffAdd"
				elseif raw:sub(1, 1) == "-" then
					o.hl = "OpenCodeDiffDelete"
				else
					o.hl = "OpenCodeToolOutput"
				end
			else
				local group = details.error and i == 1 and "OpenCodeToolErrorText" or "OpenCodeToolOutput"
				add_mark(o.marks, 4, #text, group, 206)
			end
			add(text, o)
		end
		if total > shown then
			local more = "    … " .. (total - shown) .. " more lines"
			add(more, {
				marks = { { col = 4, end_col = #more, group = "OpenCodeMuted", priority = 206 } },
				refs = false,
			})
		end
	end

	local function render_tool(part, message)
		local st = part.state or {}
		local status = st.status
		if not status then
			status = (part.time and part.time.completed) and "completed" or "running"
		end
		local icon, icon_group
		if status == "completed" then
			icon, icon_group = "✓", "OpenCodeToolDone"
		elseif status == "error" then
			icon, icon_group = "✗", "OpenCodeToolError"
		else
			icon, icon_group = "●", "OpenCodeToolRunning"
		end
		local input = st.input
		if type(input) == "string" then
			local ok, decoded = pcall(vim.json.decode, input)
			input = ok and decoded or nil
		end
		if type(input) ~= "table" then
			input = {}
		end
		local name = tostring(part.name or "tool")
		local summary, link = tool_info(name, input, directory)
		summary = truncate(summary, 66)
		local details = tool_details(part)
		local toggle_id = part.id
			or ((message.id or "m") .. ":" .. name .. tostring(part.time and part.time.created or ""))
		local has_details = #details.lines > 0
		local expanded = has_details and state.expanded[toggle_id] == true
		local arrow = has_details and (expanded and "▾" or "▸") or " "
		local duration = nil
		if part.time and part.time.created then
			local finish = part.time.completed or part.time.ran
			if finish and finish > part.time.created then
				local ms = finish - part.time.created
				if ms >= 100 then
					duration = format_ms(ms)
				end
			end
		end
		local prefix = "  " .. arrow .. " "
		local text = prefix .. icon .. "  " .. name
		local mlist = {}
		add_mark(mlist, 2, 2 + #arrow, "OpenCodeMuted", 206)
		local col = 2 + #arrow + 1
		add_mark(mlist, col, col + #icon, icon_group, 206)
		col = col + #icon + 2
		add_mark(mlist, col, col + #name, "OpenCodeToolName", 206)
		col = col + #name
		if summary ~= "" then
			col = col + 2
			local summary_group = status == "error" and "OpenCodeToolErrorText" or "OpenCodeToolSummary"
			add_mark(mlist, col, col + #summary, summary_group, 206)
			text = text .. "  " .. summary
			col = col + #summary
		end
		if duration then
			local sep = "  ·  "
			local start_col = col + #sep
			text = text .. sep .. duration
			add_mark(mlist, start_col, start_col + #duration, "OpenCodeTime", 206)
		end
		add(text, {
			marks = mlist,
			refs = false,
			link = link,
			toggle = has_details and toggle_id or nil,
		})
		if expanded then
			render_details(details)
		end
	end

	local function render_user(message)
		blank()
		local time = format_time(message.time and message.time.created)
		local label = "  You"
		local mlist = { { col = 2, end_col = 5, group = "OpenCodeUserLabel", priority = 206 } }
		if time then
			local sep = "  ·  "
			local start_col = #label + #sep
			label = label .. sep .. time
			add_mark(mlist, start_col, #label, "OpenCodeTime", 206)
		end
		add(label, { hl = "OpenCodeUserBlock", marks = mlist, refs = false })
		if type(message.files) == "table" and #message.files > 0 then
			local names = {}
			for _, file in ipairs(message.files) do
				local name = file.name or file.description
				if not name and type(file.source) == "table" then
					name = file.source.path or file.source.uri
				end
				names[#names + 1] = tostring(name or "file")
			end
			local attached = "  Attached: " .. table.concat(names, ", ")
			add(attached, {
				hl = "OpenCodeUserBlock",
				marks = { { col = 2, end_col = #attached, group = "OpenCodeAttachment", priority = 206 } },
				refs = false,
			})
		end
		render_markdown(message.text or "", "OpenCodeUserBlock")
	end

	local function render_assistant(message, show_label)
		local parts = message.content or {}
		local indexed = {}
		for index, part in ipairs(parts) do
			if part.type == "text" and part.text and part.text ~= "" then
				indexed[#indexed + 1] = { part = part, index = index }
			elseif part.type == "reasoning" and part.text and part.text ~= "" then
				indexed[#indexed + 1] = { part = part, index = index }
			elseif part.type == "tool" then
				indexed[#indexed + 1] = { part = part, index = index }
			end
		end
		if #indexed == 0 then
			return
		end
		if show_label then
			blank()
			local label = "  OpenCode"
			local mlist = { { col = 2, end_col = 10, group = "OpenCodeAssistantLabel", priority = 206 } }
			if type(message.model) == "table" and message.model.id then
				local mname = tostring(message.model.id)
				if message.model.variant and message.model.variant ~= "" and message.model.variant ~= "default" then
					mname = mname .. ":" .. tostring(message.model.variant)
				end
				mname = truncate(mname, 24)
				local sep = "  ·  "
				local start_col = #label + #sep
				label = label .. sep .. mname
				add_mark(mlist, start_col, #label, "OpenCodeTime", 206)
			end
			add(label, { marks = mlist, refs = false })
		end
		local last_part = nil
		for _, item in ipairs(indexed) do
			local part = item.part
			if part.type == "text" then
				if (last_part ~= nil or not show_label) and not is_blank() then
					blank()
				end
				render_markdown(part.text)
				last_part = "text"
			elseif part.type == "reasoning" then
				if (last_part ~= nil or not show_label) and not is_blank() then
					blank()
				end
				render_reasoning(part, message, item.index)
				last_part = "reasoning"
			elseif part.type == "tool" then
				if last_part == "text" and not is_blank() then
					blank()
				end
				render_tool(part, message)
				last_part = "tool"
			end
		end
	end

	local last_role = nil
	for _, message in ipairs(messages or {}) do
		if message.type == "user" then
			render_user(message)
			last_role = "user"
		elseif message.type == "assistant" then
			render_assistant(message, last_role ~= "assistant")
			last_role = "assistant"
		end
	end

	local permissions = opts.permissions or {}

	if opts.active and #permissions == 0 then
		blank()
		local text = "  ● Working…"
		add(text, {
			marks = { { col = 2, end_col = #text, group = "OpenCodeToolRunning", priority = 206 } },
			refs = false,
		})
	end

	if #permissions > 0 then
		for index, request in ipairs(permissions) do
			blank()
			local title = "  ⚠ Permission required"
			if #permissions > 1 then
				title = title .. " (" .. index .. "/" .. #permissions .. ")"
			end
			add(title, {
				marks = { { col = 2, end_col = #title, group = "OpenCodePermissionTitle", priority = 206 } },
				refs = false,
			})
			local action = tostring(request.action or "permission")
			local resources = type(request.resources) == "table" and request.resources or {}
			local resource_text = table.concat(resources, ", ")
			local meta = "  " .. action
			local meta_marks = {}
			add_mark(meta_marks, 2, 2 + #action, "OpenCodePermissionAction", 206)
			if resource_text ~= "" then
				local sep = "  ·  "
				local resource_start = 2 + #action + #sep
				meta = meta .. sep .. resource_text
				add_mark(meta_marks, resource_start, #meta, "OpenCodePermissionMeta", 206)
			end
			add(meta, { marks = meta_marks, refs = false })
			if type(request.message) == "string" and request.message ~= "" then
				local msg = "  " .. request.message
				add(msg, {
					marks = { { col = 2, end_col = #msg, group = "OpenCodePermissionMeta", priority = 206 } },
					refs = false,
				})
			end
			local options = {
				{ decision = "once", label = "Allow once", group = "OpenCodePermissionAllow" },
			}
			if type(request.save) == "table" and #request.save > 0 then
				options[#options + 1] = { decision = "always", label = "Always allow", group = "OpenCodePermissionAllow" }
			end
			options[#options + 1] = { decision = "reject", label = "Reject", group = "OpenCodePermissionReject" }
			for _, option in ipairs(options) do
				local text = "  › " .. option.label
				add(text, {
					marks = {
						{ col = 2, end_col = 5, group = "OpenCodeMuted", priority = 206 },
						{ col = 6, end_col = #text, group = option.group, priority = 206 },
					},
					refs = false,
					link = { permission = request, decision = option.decision },
				})
			end
			if index == #permissions then
				local hint = "  Enter on an option to respond"
				add(hint, {
					marks = { { col = 2, end_col = #hint, group = "OpenCodeMuted", priority = 206 } },
					refs = false,
				})
			end
		end
	end

	while #lines > 0 and lines[#lines] == "" do
		table.remove(lines)
	end

	if #lines == 0 then
		local title = "  󰚩 OpenCode"
		local subtitle = "  Start a conversation with the agent."
		local hints = "  i  compose   m  model   A  agent   s  sessions   ?  shortcuts"
		lines = { "", title, subtitle, "", hints }
		line_hl = {}
		marks = {
			{ lnum = 2, col = 2, end_col = #title, group = "OpenCodeAssistantLabel", priority = 206 },
			{ lnum = 3, col = 2, end_col = #subtitle, group = "OpenCodeMuted", priority = 206 },
			{ lnum = 5, col = 2, end_col = #hints, group = "OpenCodeMuted", priority = 206 },
		}
		links = {}
		toggles = {}
		code_blocks = {}
	end

	return lines, line_hl, marks, links, toggles, code_blocks
end

-- Page buffer / window --------------------------------------------------------

function M.set_status(status)
	if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
		vim.b[state.buf].opencode_status = status or ""
		redraw_winbar()
	end
end

local set_maps

local function create_buf()
	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].filetype = "opencode_chat"
	vim.bo[buf].buftype = "nofile"
	vim.bo[buf].buflisted = false
	vim.bo[buf].bufhidden = "hide"
	vim.bo[buf].swapfile = false
	vim.bo[buf].undofile = false
	vim.bo[buf].modifiable = false
	vim.bo[buf].tabstop = 4
	vim.b[buf].opencode_title = ""
	vim.b[buf].opencode_status = ""
	vim.b[buf].opencode_meta = ""
	vim.b[buf].opencode_page = true
	set_maps(buf)
	return buf
end

local function ensure_win(focus)
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		if focus then
			vim.api.nvim_set_current_win(state.win)
		end
		return state.win
	end

	if not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
		state.buf = create_buf()
	end

	local prev = vim.api.nvim_get_current_win()
	vim.cmd("botright vsplit")
	local win = vim.api.nvim_get_current_win()
	vim.api.nvim_win_set_buf(win, state.buf)
	vim.wo[win].number = false
	vim.wo[win].relativenumber = false
	vim.wo[win].signcolumn = "no"
	vim.wo[win].foldcolumn = "0"
	vim.wo[win].wrap = true
	vim.wo[win].linebreak = true
	vim.wo[win].breakindent = true
	vim.wo[win].list = false
	vim.wo[win].spell = false
	vim.wo[win].cursorline = false
	vim.wo[win].winfixwidth = true
	vim.wo[win].scrolloff = 2
	vim.wo[win].winbar =
		"%#OpenCodeWinBar#  󰚩 OpenCode  %#OpenCodeWinBarTitle#%{get(b:, 'opencode_title', '')}%#OpenCodeWinBarStatus#%{get(b:, 'opencode_status', '')}%=%#OpenCodeWinBarMeta#%{get(b:, 'opencode_meta', '')}  %#OpenCodeWinBar#"
	vim.api.nvim_win_set_width(win, panel_width())
	state.win = win

	if focus then
		vim.api.nvim_set_current_win(win)
	else
		vim.api.nvim_set_current_win(prev)
	end
	return win
end

function M.visible()
	return state.win ~= nil
		and vim.api.nvim_win_is_valid(state.win)
		and state.buf ~= nil
		and vim.api.nvim_buf_is_valid(state.buf)
		and vim.api.nvim_win_get_buf(state.win) == state.buf
end

function M.focus()
	if M.visible() then
		vim.api.nvim_set_current_win(state.win)
	end
end

function M.hide()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		pcall(vim.api.nvim_win_close, state.win, true)
	end
	state.win = nil
end

function M.open(session, opts)
	opts = opts or {}
	local previous_id = state.session and state.session.id
	state.session = session
	if not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
		state.buf = create_buf()
	end
	vim.b[state.buf].opencode_title = truncate(session.title or "New chat", 26)
	if previous_id ~= session.id then
		vim.b[state.buf].opencode_status = ""
		vim.b[state.buf].opencode_meta = ""
		state.links = {}
		state.toggles = {}
		state.follow = true
		state.last_messages = nil
		state.last_opts = nil
		M.render_loading()
	end
	ensure_win(opts.focus)
end

function M.refresh_width()
	if M.visible() then
		pcall(vim.api.nvim_win_set_width, state.win, panel_width())
	end
end

function M.render_loading()
	if not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
		return
	end
	local buf = state.buf
	vim.bo[buf].modifiable = true
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "", "  Loading conversation…" })
	vim.bo[buf].modifiable = false
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	vim.api.nvim_buf_set_extmark(buf, ns, 1, 2, {
		end_row = 1,
		end_col = 2 + #"Loading conversation…",
		hl_group = "OpenCodeMuted",
	})
	state.links = {}
	state.toggles = {}
end

function M.render(messages, opts)
	opts = opts or {}
	local buf = state.buf
	if not buf or not vim.api.nvim_buf_is_valid(buf) then
		return
	end
	if opts.session and state.session and opts.session.id ~= state.session.id then
		return
	end
	state.last_messages = messages
	state.last_opts = opts

	local win = state.win
	local view, was_following = nil, state.follow
	if win and vim.api.nvim_win_is_valid(win) then
		view = vim.api.nvim_win_call(win, vim.fn.winsaveview)
		if state.follow then
			was_following = true
		end
	end

	local lines, line_hl, marks, links, toggles, code_blocks = render_messages(messages, opts)

	if not opts.active then
		for _, block in ipairs(code_blocks) do
			local highlights = highlight_code(block.lang, block.code)
			for _, h in ipairs(highlights) do
				marks[#marks + 1] = {
					lnum = block.base_lnum + h.row,
					end_lnum = block.base_lnum + h.end_row,
					col = block.prefix_len + h.col,
					end_col = block.prefix_len + h.end_col,
					group = h.group,
					priority = 203,
				}
			end
		end
	end

	if opts.session then
		if type(opts.session.title) == "string" and opts.session.title ~= "" then
			vim.b[buf].opencode_title = truncate(opts.session.title, 26)
		end
	end
	vim.b[buf].opencode_meta = build_meta(opts.session, messages)

	state.rendering = true
	vim.bo[buf].modifiable = true
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	for _, item in ipairs(line_hl) do
		if item.lnum >= 1 and item.lnum <= #lines then
			vim.api.nvim_buf_set_extmark(buf, ns, item.lnum - 1, 0, {
				line_hl_group = item.group,
				priority = 120,
			})
		end
	end
	for _, mark in ipairs(marks) do
		local start_row = mark.lnum - 1
		local end_row = (mark.end_lnum or mark.lnum) - 1
		local end_col = mark.end_col or mark.col
		if
			start_row >= 0
			and start_row < #lines
			and end_row >= start_row
			and end_row < #lines
			and (mark.col < end_col or end_row > start_row)
		then
			vim.api.nvim_buf_set_extmark(buf, ns, start_row, mark.col, {
				end_row = end_row,
				end_col = end_col,
				hl_group = mark.group,
				priority = mark.priority or 200,
			})
		end
	end
	vim.bo[buf].modifiable = false
	state.links = links or {}
	state.toggles = toggles or {}

	if win and vim.api.nvim_win_is_valid(win) then
		if was_following then
			local last = math.max(1, #lines)
			pcall(vim.api.nvim_win_set_cursor, win, { last, 0 })
			state.follow = true
		elseif view then
			view.lnum = math.min(view.lnum, #lines)
			pcall(vim.api.nvim_win_call, win, function()
				vim.fn.winrestview(view)
			end)
		end
	end

	vim.b[buf].opencode_status = opts.active and "  ● running" or ""
	state.rendering = false
	redraw_winbar()
end

function M.activate()
	if not state.buf or vim.api.nvim_get_current_buf() ~= state.buf then
		return
	end
	local lnum = vim.api.nvim_win_get_cursor(0)[1]
	local link = state.links[lnum]
	if link then
		if link.permission then
			require("mistcode.opencode").reply_permission(link.permission, link.decision)
		elseif link.path then
			require("mistcode.opencode").open_ref(link)
		elseif link.url then
			vim.ui.open(link.url)
		end
		return
	end
	local id = state.toggles[lnum]
	if id then
		state.expanded[id] = state.expanded[id] and nil or true
		state.follow = false
		if state.last_messages then
			M.render(state.last_messages, state.last_opts or {})
		end
	end
end

function M.toggle_details()
	if not state.buf or vim.api.nvim_get_current_buf() ~= state.buf then
		return
	end
	local lnum = vim.api.nvim_win_get_cursor(0)[1]
	local id = state.toggles[lnum]
	if not id then
		return
	end
	state.expanded[id] = state.expanded[id] and nil or true
	state.follow = false
	if state.last_messages then
		M.render(state.last_messages, state.last_opts or {})
	end
end

function M.show_help()
	if state.help_win and vim.api.nvim_win_is_valid(state.help_win) then
		pcall(vim.api.nvim_win_close, state.help_win, true)
		state.help_win = nil
		return
	end
	local lines = {
		"  OpenCode shortcuts",
		"",
		"  i / a     compose message  (Enter newline · <C-s> send)",
		"  Enter     open file link / permission option / toggle block",
		"  t         expand or collapse tool output / reasoning",
		"  x         stop the current run",
		"  m         switch model          A   switch agent",
		"  n         new chat              s   resume session",
		"  d         files changed in this session",
		"  r         refresh transcript    q   hide panel",
		"  ?         close this help",
	}
	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].filetype = "opencode_help"
	vim.bo[buf].bufhidden = "wipe"
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false
	local width = 64
	local height = #lines
	local row = math.max(0, math.floor((vim.o.lines - height) / 2) - 2)
	local col = math.max(0, math.floor((vim.o.columns - width) / 2))
	local win = vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		width = width,
		height = height,
		row = row,
		col = col,
		style = "minimal",
		border = "rounded",
		title = " Help ",
		title_pos = "center",
		zindex = 70,
	})
	vim.wo[win].wrap = false
	vim.wo[win].number = false
	vim.wo[win].signcolumn = "no"
	vim.wo[win].foldcolumn = "0"
	vim.wo[win].cursorline = false
	vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder,FloatTitle:OpenCodeWinBar"
	state.help_win = win
	local ns_help = vim.api.nvim_create_namespace("mistcode.opencode.help")
	vim.api.nvim_buf_set_extmark(buf, ns_help, 0, 2, {
		end_row = 0,
		end_col = #lines[1],
		hl_group = "OpenCodeWinBar",
	})
	for i = 3, #lines do
		local l = lines[i]
		local key_end = l:find("  ", 3)
		if key_end then
			vim.api.nvim_buf_set_extmark(buf, ns_help, i - 1, 2, {
				end_row = i - 1,
				end_col = key_end - 1,
				hl_group = "OpenCodeMarkdownBullet",
			})
		end
	end
	local function close()
		if win and vim.api.nvim_win_is_valid(win) then
			pcall(vim.api.nvim_win_close, win, true)
		end
		if state.help_win == win then
			state.help_win = nil
		end
	end
	for _, lhs in ipairs({ "q", "<Esc>", "?", "<CR>" }) do
		vim.keymap.set("n", lhs, close, { buffer = buf, silent = true, nowait = true })
	end
end

set_maps = function(buf)
	local function map(lhs, fn, desc)
		vim.keymap.set("n", lhs, fn, { buffer = buf, silent = true, nowait = true, desc = desc })
	end
	map("i", function()
		require("mistcode.opencode").compose()
	end, "Compose message")
	map("a", function()
		require("mistcode.opencode").compose()
	end, "Compose message")
	map("<CR>", function()
		M.activate()
	end, "Open link or toggle")
	map("t", function()
		M.toggle_details()
	end, "Toggle details")
	map("x", function()
		require("mistcode.opencode").interrupt()
	end, "Stop generation")
	map("m", function()
		require("mistcode.opencode").pick_model()
	end, "Switch model")
	map("A", function()
		require("mistcode.opencode").pick_agent()
	end, "Switch agent")
	map("n", function()
		require("mistcode.opencode").new_chat_prompt()
	end, "New chat")
	map("s", function()
		require("mistcode.opencode").pick_session()
	end, "Resume session")
	map("d", function()
		require("mistcode.opencode").show_diff()
	end, "Session changes")
	map("r", function()
		require("mistcode.opencode").refresh()
	end, "Refresh transcript")
	map("?", function()
		M.show_help()
	end, "Shortcuts")
	map("q", function()
		require("mistcode.opencode").toggle()
	end, "Hide panel")
end

function M.setup()
	local group = vim.api.nvim_create_augroup("mistcode.opencode_page", { clear = true })
	vim.api.nvim_create_autocmd("VimResized", {
		group = group,
		callback = function()
			M.refresh_width()
		end,
	})
	vim.api.nvim_create_autocmd("WinClosed", {
		group = group,
		callback = function(ev)
			if state.win and tonumber(ev.match) == state.win then
				state.win = nil
			end
			if state.help_win and tonumber(ev.match) == state.help_win then
				state.help_win = nil
			end
		end,
	})
	vim.api.nvim_create_autocmd("VimLeavePre", {
		group = group,
		callback = function()
			if state.help_win and vim.api.nvim_win_is_valid(state.help_win) then
				pcall(vim.api.nvim_win_close, state.help_win, true)
			end
		end,
	})
	vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
		group = group,
		callback = function()
			if state.rendering or not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
				return
			end
			if vim.api.nvim_get_current_buf() ~= state.buf then
				return
			end
			local win = vim.api.nvim_get_current_win()
			if not win or not vim.api.nvim_win_is_valid(win) then
				return
			end
			local count = vim.api.nvim_buf_line_count(state.buf)
			local lnum = vim.api.nvim_win_get_cursor(win)[1]
			state.follow = lnum >= math.max(1, count - 1)
		end,
	})
end

return M
