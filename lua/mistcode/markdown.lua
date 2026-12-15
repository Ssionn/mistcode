-- Markdown viewer toggle.
--
-- Markdown buffers start raw. Toggling the viewer turns the current buffer into
-- a rendered Markdown view (render-markdown.nvim) with wrapping, no line
-- numbers/signs and no cursorline, and restores the original window options
-- when toggled back.

local M = {}

local VIEW_OPTIONS = {
	wrap = true,
	linebreak = true,
	breakindent = true,
	number = false,
	relativenumber = false,
	signcolumn = "no",
	foldcolumn = "0",
	cursorline = false,
	list = false,
}

local OPTION_KEYS = vim.tbl_keys(VIEW_OPTIONS)
table.sort(OPTION_KEYS)

local function is_markdown(buf)
	return vim.bo[buf].filetype == "markdown"
end

local function save_window(win)
	if vim.w[win].mistcode_markdown_saved then
		return
	end
	local saved = {}
	for _, key in ipairs(OPTION_KEYS) do
		saved[key] = vim.wo[win][key]
	end
	vim.w[win].mistcode_markdown_saved = saved
end

local function apply_window(win, viewer)
	if not vim.api.nvim_win_is_valid(win) then
		return
	end
	if viewer then
		save_window(win)
		for key, value in pairs(VIEW_OPTIONS) do
			pcall(function()
				vim.wo[win][key] = value
			end)
		end
	else
		local saved = vim.w[win].mistcode_markdown_saved
		if saved then
			for key, value in pairs(saved) do
				pcall(function()
					vim.wo[win][key] = value
				end)
			end
			vim.w[win].mistcode_markdown_saved = nil
		end
	end
end

local function apply_buffer(buf, viewer)
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		apply_window(win, viewer)
	end
end

local function set_renderer(buf, enabled)
	local ok, render = pcall(require, "render-markdown")
	if not ok then
		return false
	end
	if enabled then
		if type(render.buf_enable) == "function" then
			pcall(render.buf_enable)
		else
			pcall(render.buf_toggle)
		end
	else
		if type(render.buf_disable) == "function" then
			pcall(render.buf_disable)
		else
			pcall(render.buf_toggle)
		end
	end
	return true
end

function M.enabled(buf)
	buf = buf or vim.api.nvim_get_current_buf()
	return vim.b[buf].mistcode_markdown_viewer == true
end

function M.set(enabled, buf)
	buf = buf or vim.api.nvim_get_current_buf()
	if not is_markdown(buf) then
		vim.notify("Markdown view: open a Markdown buffer first", vim.log.levels.WARN)
		return false
	end
	if enabled == nil then
		enabled = not M.enabled(buf)
	end
	if not set_renderer(buf, enabled) then
		vim.notify("Markdown view: render-markdown.nvim is not available", vim.log.levels.ERROR)
		return false
	end
	vim.b[buf].mistcode_markdown_viewer = enabled
	apply_buffer(buf, enabled)
	pcall(vim.cmd, "redraw")
	return true
end

function M.toggle(buf)
	return M.set(nil, buf)
end

function M.setup()
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = vim.api.nvim_create_augroup("mistcode.markdown", { clear = true }),
		callback = function(args)
			if vim.b[args.buf].mistcode_markdown_viewer then
				apply_buffer(args.buf, true)
				set_renderer(args.buf, true)
			end
		end,
	})
	vim.api.nvim_create_autocmd("FileType", {
		group = "mistcode.markdown",
		pattern = "markdown",
		callback = function(args)
			if vim.b[args.buf].mistcode_markdown_viewer == nil then
				vim.b[args.buf].mistcode_markdown_viewer = false
			end
		end,
	})
	vim.api.nvim_create_user_command("MarkdownView", function(opts)
		local arg = vim.trim((opts.args or ""):lower())
		if arg == "on" or arg == "enable" then
			M.set(true)
		elseif arg == "off" or arg == "disable" then
			M.set(false)
		else
			M.toggle()
		end
	end, {
		desc = "Toggle rendered Markdown viewer",
		nargs = "?",
		force = true,
		complete = function(arg_lead)
			local matches = {}
			for _, option in ipairs({ "on", "off" }) do
				if option:find((arg_lead or ""):lower(), 1, true) == 1 then
					matches[#matches + 1] = option
				end
			end
			return matches
		end,
	})
end

M._internal = {
	VIEW_OPTIONS = VIEW_OPTIONS,
	apply_buffer = apply_buffer,
}

return M
