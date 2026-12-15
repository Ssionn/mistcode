-- Complete offline Laravel Blade documentation browser.
--
-- The official Laravel Blade documentation Markdown is cached under
-- `stdpath("data")/mistcode/docs/blade.md` and shown in a Snacks picker with
-- section previews. Selecting a section opens the cached Markdown at that
-- heading. Use `:BladeDocs refresh` to re-download the docs.

local M = {}

local DOCS_URL = "https://raw.githubusercontent.com/laravel/docs/13.x/blade.md"
local DOCS_VERSION = "Laravel 13.x"

local function docs_path()
	return vim.fs.joinpath(vim.fn.stdpath("data"), "mistcode", "docs", "blade.md")
end

local function fetch_docs()
	local path = docs_path()
	local dir = vim.fs.dirname(path)
	vim.fn.mkdir(dir, "p")
	local tmp = path .. ".tmp"
	local ok = false
	for _, url in ipairs({ DOCS_URL, "https://raw.githubusercontent.com/laravel/docs/master/blade.md" }) do
		local res = vim.system({
			"curl",
			"-fsSL",
			"--max-time",
			"20",
			"-o",
			tmp,
			url,
		}, { text = true }):wait(25000)
		if res and res.code == 0 and vim.fn.filereadable(tmp) == 1 and vim.fn.getfsize(tmp) > 1000 then
			ok = os.rename(tmp, path) ~= nil
			if ok then
				break
			end
		end
	end
	if not ok then
		pcall(os.remove, tmp)
	end
	return ok
end

local function ensure_docs(refresh)
	local path = docs_path()
	if refresh then
		if fetch_docs() then
			vim.notify("Blade docs updated", vim.log.levels.INFO)
		else
			vim.notify("Could not refresh Blade docs" .. (vim.fn.filereadable(path) == 1 and " (using cached copy)" or ""), vim.log.levels.WARN)
		end
	end
	if vim.fn.filereadable(path) ~= 1 then
		if fetch_docs() then
			return path
		end
		vim.notify("Laravel Blade docs are not cached and could not be downloaded", vim.log.levels.ERROR)
		return nil
	end
	return path
end

local function is_fence(line)
	return line:match("^%s*```") ~= nil or line:match("^%s*~~~") ~= nil
end

local function parse_sections(path)
	local lines = vim.fn.readfile(path)
	local headings = {}
	local in_code = false
	for i, line in ipairs(lines) do
		if is_fence(line) then
			in_code = not in_code
		elseif not in_code then
			local hashes, title = line:match("^(#+)%s+(.+)$")
			if hashes then
				headings[#headings + 1] = {
					level = #hashes,
					title = vim.trim(title),
					lnum = i,
				}
			end
		end
	end
	local stack = {}
	for idx, heading in ipairs(headings) do
		local next_lnum = #lines
		if headings[idx + 1] then
			next_lnum = headings[idx + 1].lnum - 1
		end
		local parents = {}
		for level = 1, heading.level - 1 do
			if stack[level] then
				parents[#parents + 1] = stack[level]
			end
		end
		heading.parent = table.concat(parents, " › ")
		for level = heading.level + 1, #stack do
			stack[level] = nil
		end
		stack[heading.level] = heading.title
		local body = {}
		for line = heading.lnum, next_lnum do
			body[#body + 1] = lines[line] or ""
		end
		heading.preview = table.concat(body, "\n")
	end
	return lines, headings
end

local function open_docs_at(path, lnum)
	local existing
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		local buf = vim.api.nvim_win_get_buf(win)
		if vim.api.nvim_buf_get_name(buf) == path then
			existing = win
			break
		end
	end
	if existing then
		vim.api.nvim_set_current_win(existing)
	else
		vim.cmd("vsplit " .. vim.fn.fnameescape(path))
	end
	vim.bo.filetype = "markdown"
	vim.api.nvim_win_set_cursor(0, { math.max(1, lnum or 1), 0 })
	vim.cmd("normal! zz")
end

local function format_item(item)
	if item.full then
		return {
			{ "󰈙  ", "OpenCodePaletteIcon" },
			{ "Open full Blade documentation", "OpenCodePaletteLabel" },
			{ "  " .. DOCS_VERSION .. " · Blade Templates", "OpenCodePaletteDesc" },
		}
	end
	local indent = string.rep("  ", math.max(0, item.level - 1))
	return {
		{ indent .. "#" .. item.level .. "  ", "OpenCodePaletteIcon" },
		{ item.title, "OpenCodePaletteLabel" },
		{ "  " .. (item.parent ~= "" and item.parent or DOCS_VERSION), "OpenCodePaletteDesc" },
	}
end

function M.docs(opts)
	opts = opts or {}
	local path = ensure_docs(opts.refresh)
	if not path then
		return
	end
	local lines, headings = parse_sections(path)
	if #headings == 0 then
		vim.notify("No Blade documentation sections found", vim.log.levels.WARN)
		return
	end
	local items = {
		{
			text = "open full Blade documentation laravel docs",
			label = "Open full Blade documentation",
			desc = DOCS_VERSION .. " · Blade Templates",
			full = true,
			preview = {
				text = table.concat(vim.list_slice(lines, 1, math.min(#lines, 120)), "\n"),
				ft = "markdown",
			},
		},
	}
	for _, heading in ipairs(headings) do
		items[#items + 1] = {
			text = heading.title .. " " .. heading.parent .. " " .. heading.preview,
			label = heading.title,
			desc = heading.parent,
			level = heading.level,
			lnum = heading.lnum,
			title = heading.title,
			parent = heading.parent,
			preview = {
				text = heading.preview,
				ft = "markdown",
			},
		}
	end

	return require("snacks").picker.pick({
		title = "Laravel Blade docs · " .. DOCS_VERSION,
		prompt = "󰈙 ",
		items = items,
		layout = { preset = "mistcode" },
		preview = "preview",
		format = format_item,
		matcher = { sort_empty = false },
		confirm = function(picker, item)
			picker:close()
			if not item then
				return
			end
			vim.schedule(function()
				open_docs_at(path, item.full and 1 or item.lnum)
			end)
		end,
	})
end

function M.open()
	local path = ensure_docs(false)
	if path then
		open_docs_at(path, 1)
	end
end

function M.setup()
	vim.api.nvim_create_user_command("BladeDocs", function(opts)
		local arg = vim.trim(opts.args or "")
		if arg == "refresh" then
			M.docs({ refresh = true })
		elseif arg == "full" then
			M.open()
		else
			M.docs()
		end
	end, {
		desc = "Browse Laravel Blade documentation",
		nargs = "?",
		force = true,
		complete = function(arg_lead)
			local matches = {}
			for _, option in ipairs({ "full", "refresh" }) do
				if option:find((arg_lead or ""):lower(), 1, true) == 1 then
					matches[#matches + 1] = option
				end
			end
			return matches
		end,
	})
end

M._internal = {
	docs_path = docs_path,
	fetch_docs = fetch_docs,
	ensure_docs = ensure_docs,
	parse_sections = parse_sections,
}

return M
