-- Mistcode-styled project selector.
--
-- Switches Neovim's working directory to another project (like PhpStorm's
-- project widget) and remembers recently used projects. The dashboard's
-- workspace card uses this to change the project shown there.

local M = {}

local function notify(message, level)
	vim.notify("Projects: " .. message, level or vim.log.levels.INFO)
end

local function state_file()
	return vim.fn.stdpath("state") .. "/mistcode_projects.json"
end

local function read_recent()
	local file = io.open(state_file(), "r")
	if not file then
		return {}
	end
	local content = file:read("*a")
	file:close()
	local ok, decoded = pcall(vim.json.decode, content or "")
	if not ok or type(decoded) ~= "table" then
		return {}
	end
	local out = {}
	for _, path in ipairs(decoded) do
		if type(path) == "string" and path ~= "" then
			out[#out + 1] = vim.fs.normalize(path)
		end
	end
	return out
end

local function write_recent(list)
	local encoded = vim.json.encode(list)
	local file = io.open(state_file(), "w")
	if file then
		file:write(encoded)
		file:close()
	end
end

local function touch(path)
	path = vim.fs.normalize(path)
	local list = { path }
	for _, item in ipairs(read_recent()) do
		if item ~= path and vim.fn.isdirectory(item) == 1 then
			list[#list + 1] = item
		end
	end
	while #list > 12 do
		table.remove(list)
	end
	write_recent(list)
end

local function find_git_root(dir)
	dir = vim.fs.normalize(dir or vim.fn.getcwd())
	local current = dir
	while current and current ~= "" do
		if vim.uv.fs_stat(current .. "/.git") then
			return current
		end
		local parent = vim.fs.dirname(current)
		if not parent or parent == current then
			break
		end
		current = parent
	end
end

local function project_root(dir)
	return find_git_root(dir) or vim.fs.normalize(dir or vim.fn.getcwd())
end

local function current_root()
	return project_root(vim.fn.getcwd())
end

-- exported below for tests
local _find_git_root = find_git_root

local function display_path(path)
	local home = vim.env.HOME or vim.fn.expand("~")
	local normalized = vim.fs.normalize(path)
	if normalized == home then
		return "~"
	end
	if normalized:sub(1, #home + 1) == home .. "/" then
		return "~" .. normalized:sub(#home + 1)
	end
	return normalized
end

local function discover()
	local current = current_root()
	local seen = {}
	local items = {}

	local function add(path, recent)
		if not path or path == "" then
			return
		end
		path = vim.fs.normalize(path)
		if seen[path] or vim.fn.isdirectory(path) ~= 1 then
			return
		end
		seen[path] = true
		items[#items + 1] = {
			kind = "project",
			path = path,
			name = vim.fs.basename(path),
			display = vim.fs.basename(path),
			current = path == current,
			recent = recent,
		}
	end

	add(current)
	for _, path in ipairs(read_recent()) do
		add(path, true)
	end

	local ok, oldfiles = pcall(function()
		local out = {}
		for file in require("snacks").dashboard.oldfiles() do
			local root = find_git_root(vim.fs.dirname(file))
			if root and vim.fn.isdirectory(root) == 1 then
				out[#out + 1] = root
			end
			if #out >= 30 then
				break
			end
		end
		return out
	end)
	if ok and oldfiles then
		for _, path in ipairs(oldfiles) do
			add(path, false)
		end
	end

	local parent = vim.fs.dirname(current)
	if parent and vim.fn.isdirectory(parent) == 1 then
		local entries = vim.fs.dir(parent) or function() end
		local siblings = {}
		for name in entries do
			if name:sub(1, 1) ~= "." then
				local path = vim.fs.normalize(parent .. "/" .. name)
				if vim.fn.isdirectory(path) == 1 and vim.uv.fs_stat(path .. "/.git") then
					siblings[#siblings + 1] = path
				end
			end
		end
		table.sort(siblings)
		for _, path in ipairs(siblings) do
			add(path, false)
		end
	end

	for _, item in ipairs(items) do
		item.text = (item.current and "current " or "") .. (item.name or "") .. " " .. (item.path or "")
	end

	items[#items + 1] = {
		kind = "browse",
		browse = true,
		path = "",
		name = "Browse folders…",
		display = "Browse folders…",
		text = "browse folders choose directory project",
	}
	return items, current
end

local function display_width(text)
	return vim.fn.strdisplaywidth(text or "")
end

local function truncate(text, max_width)
	text = tostring(text or "")
	if max_width <= 0 then
		return ""
	end
	if display_width(text) <= max_width then
		return text
	end
	local out, used = {}, 0
	for _, char in ipairs(vim.fn.split(text, "\\zs")) do
		local w = display_width(char)
		if used + w > max_width - 1 then
			break
		end
		out[#out + 1] = char
		used = used + w
	end
	return table.concat(out) .. "…"
end

local function align(text, width, right)
	text = truncate(text, width)
	local pad = math.max(0, width - display_width(text))
	local spaces = string.rep(" ", pad)
	return right and (spaces .. text) or (text .. spaces)
end

local function format_item(item)
	if not item then
		return {}
	end
	if item.browse then
		return {
			{ align("󰉋", 2) .. " ", "ProjectSelectorIconProject" },
			{ align(item.display or "Browse folders…", 24), "ProjectSelectorBrowse" },
			{ "  " },
			{ truncate("choose any directory", 48), "ProjectSelectorPath" },
		}
	end
	local icon = item.current and "●" or "󰉋"
	local icon_hl = item.current and "ProjectSelectorIconCurrent" or "ProjectSelectorIconProject"
	local name_hl = item.current and "ProjectSelectorCurrentName" or "ProjectSelectorName"
	return {
		{ align(icon, 2) .. " ", icon_hl },
		{ align(item.display or item.name or "", 24), name_hl },
		{ "  " },
		{ truncate(display_path(item.path), 48), "ProjectSelectorPath" },
	}
end

local function prompt_browse(opts)
	local current = current_root() or vim.fn.getcwd()
	local input = vim.fn.input({
		prompt = "Project directory: ",
		default = current .. "/",
		completion = "dir",
	})
	if type(input) ~= "string" then
		return
	end
	input = vim.trim(input)
	if input == "" then
		return
	end
	local dir = vim.fs.normalize(vim.fn.expand(input))
	if vim.fn.isdirectory(dir) ~= 1 then
		notify("Not a directory: " .. dir, vim.log.levels.ERROR)
		return
	end
	M.change(dir, opts)
end

function M.change(dir, opts)
	opts = opts or {}
	dir = vim.fs.normalize(vim.fn.expand(dir))
	if vim.fn.isdirectory(dir) ~= 1 then
		notify("Not a directory: " .. dir, vim.log.levels.ERROR)
		return
	end
	vim.fn.chdir(dir)
	touch(dir)
	local name = vim.fs.basename(dir)
	notify("Switched to " .. name, vim.log.levels.INFO)
	pcall(vim.cmd, "redrawstatus")
	vim.api.nvim_exec_autocmds("User", {
		pattern = "MistcodeProjectChanged",
		data = { cwd = dir, name = name },
	})
	if opts.on_change then
		opts.on_change(dir)
	end
end

function M.select(opts)
	opts = opts or {}
	local items, current = discover()
	local title = "Projects"
	if current and current ~= "" then
		title = title .. " · " .. vim.fs.basename(current)
	end
	return require("snacks").picker.pick({
		title = title,
		prompt = "󰉋 ",
		finder = function()
			local fresh = discover()
			return fresh
		end,
		format = format_item,
		layout = { preset = "projects" },
		matcher = { sort_empty = false },
		confirm = function(picker, item)
			if not item then
				return
			end
			picker:close()
			if item.browse then
				vim.schedule(function()
					prompt_browse(opts)
				end)
				return
			end
			vim.schedule(function()
				M.change(item.path, opts)
			end)
		end,
	})
end

function M.setup()
	vim.api.nvim_create_user_command("Projects", function()
		M.select()
	end, { desc = "Switch project", force = true })
end

M._internal = {
	discover = discover,
	current_root = current_root,
	change = M.change,
	project_root = project_root,
	find_git_root = _find_git_root,
	read_recent = read_recent,
	write_recent = write_recent,
	touch = touch,
}

return M
