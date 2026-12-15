-- Multiline floating composer for OpenCode prompts.
--
-- Enter inserts a newline; <C-s> sends; Esc cancels. Cancelled text is kept as
-- a per-chat draft so reopening the composer restores it.

local M = {}

local state = {
	win = nil,
	buf = nil,
	opts = nil,
	geom = nil,
	drafts = {},
}

local group = vim.api.nvim_create_augroup("mistcode.opencode_composer", { clear = true })

local function is_open()
	return state.win ~= nil and vim.api.nvim_win_is_valid(state.win)
end

local function geometry(lines)
	local columns, rows = vim.o.columns, vim.o.lines
	local width = math.min(100, math.max(48, columns - 16))
	if columns < 64 then
		width = math.max(30, columns - 4)
	end
	local display_rows = 0
	for _, line in ipairs(lines) do
		local display_width = vim.fn.strdisplaywidth(line or "")
		display_rows = display_rows + math.max(1, math.ceil(display_width / math.max(10, width)))
	end
	local height = math.min(12, math.max(3, display_rows))
	local row = math.max(0, rows - height - 5)
	local col = math.max(0, math.floor((columns - width) / 2))
	return width, height, row, col
end

local function resize()
	if not is_open() then
		return
	end
	local lines = vim.api.nvim_buf_get_lines(state.buf, 0, -1, false)
	local width, height, row, col = geometry(lines)
	local g = state.geom
	if g and g.width == width and g.height == height and g.row == row and g.col == col then
		return
	end
	state.geom = { width = width, height = height, row = row, col = col }
	pcall(vim.api.nvim_win_set_config, state.win, {
		relative = "editor",
		width = width,
		height = height,
		row = row,
		col = col,
	})
end

local function take_content()
	if not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
		return ""
	end
	return table.concat(vim.api.nvim_buf_get_lines(state.buf, 0, -1, false), "\n")
end

local function teardown()
	local opts = state.opts
	local win, buf = state.win, state.buf
	state.win, state.buf, state.opts, state.geom = nil, nil, nil, nil
	if win and vim.api.nvim_win_is_valid(win) then
		pcall(vim.api.nvim_win_close, win, true)
	end
	if buf and vim.api.nvim_buf_is_valid(buf) then
		pcall(vim.api.nvim_buf_delete, buf, { force = true })
	end
	return opts
end

local function submit()
	if not is_open() then
		return
	end
	local text = take_content():gsub("%s+$", "")
	if vim.trim(text) == "" then
		return
	end
	local opts = state.opts
	if opts and opts.draft_key then
		state.drafts[opts.draft_key] = nil
	end
	pcall(vim.cmd, "stopinsert")
	local captured = teardown()
	if captured and captured.on_submit then
		vim.schedule(function()
			captured.on_submit(text)
		end)
	end
end

local function cancel()
	if not is_open() then
		return
	end
	local text = take_content()
	local opts = state.opts
	if opts and opts.draft_key and vim.trim(text) ~= "" then
		state.drafts[opts.draft_key] = text
	end
	pcall(vim.cmd, "stopinsert")
	teardown()
end

function M.open(opts)
	opts = opts or {}
	if is_open() then
		cancel()
	end
	local title = opts.title or "Message"
	local draft_key = opts.draft_key or title
	local initial = opts.initial
	if initial == nil then
		initial = state.drafts[draft_key]
	end
	state.drafts[draft_key] = nil

	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].filetype = "opencode_prompt"
	vim.bo[buf].buflisted = false
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].swapfile = false
	vim.bo[buf].undofile = false
	vim.bo[buf].modifiable = true

	local lines = initial and vim.split(initial, "\n", { plain = true }) or { "" }
	if #lines == 0 then
		lines = { "" }
	end
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

	local width, height, row, col = geometry(lines)
	state.geom = { width = width, height = height, row = row, col = col }

	local context = opts.context
	local context_label = "no file context"
	if context then
		local name = vim.fn.fnamemodify(context.name or "file", ":t")
		context_label = "attached: " .. name
	end
	local footer = " " .. context_label .. "  ·  <C-s> send  ·  Esc cancel "
	local border_title = " " .. (opts.icon or "󰭹") .. " " .. title .. " "

	local win = vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		width = width,
		height = height,
		row = row,
		col = col,
		style = "minimal",
		border = "rounded",
		title = border_title,
		title_pos = "left",
		footer = footer,
		footer_pos = "right",
		zindex = 60,
	})

	state.win, state.buf, state.opts = win, buf, opts
	vim.wo[win].wrap = true
	vim.wo[win].linebreak = true
	vim.wo[win].breakindent = true
	vim.wo[win].number = false
	vim.wo[win].relativenumber = false
	vim.wo[win].signcolumn = "no"
	vim.wo[win].foldcolumn = "0"
	vim.wo[win].spell = false
	vim.wo[win].cursorline = true
	vim.wo[win].winhighlight =
		"Normal:OpenCodeComposer,FloatBorder:OpenCodeComposerBorder,FloatTitle:OpenCodeComposerTitle,FloatFooter:OpenCodeComposerMeta"

	local function map(mode, lhs, fn, desc)
		vim.keymap.set(mode, lhs, fn, { buffer = buf, silent = true, nowait = true, desc = desc })
	end
	for _, mode in ipairs({ "i", "n" }) do
		map(mode, "<C-s>", submit, "Send message")
		map(mode, "<C-c>", cancel, "Cancel message")
	end
	map("i", "<Esc>", cancel, "Cancel message")
	map("n", "<Esc>", cancel, "Cancel message")
	map("n", "q", cancel, "Cancel message")
	map("n", "<CR>", function()
		vim.cmd("startinsert!")
	end, "Start typing")

	local last = lines[#lines] or ""
	vim.api.nvim_win_set_cursor(win, { #lines, #last })
	vim.schedule(function()
		if is_open() and vim.api.nvim_get_current_win() == win then
			vim.cmd("startinsert!")
		end
	end)
end

vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
	group = group,
	callback = function()
		vim.schedule(resize)
	end,
})
vim.api.nvim_create_autocmd("VimResized", {
	group = group,
	callback = function()
		vim.schedule(resize)
	end,
})
vim.api.nvim_create_autocmd("WinClosed", {
	group = group,
	callback = function(ev)
		if state.win and tonumber(ev.match) == state.win then
			state.win, state.buf, state.opts, state.geom = nil, nil, nil, nil
		end
	end,
})

return M
