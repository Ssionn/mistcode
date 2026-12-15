-- lazygit in a floating terminal.
--
-- Opens lazygit rooted at the current buffer's git repository (falling back to
-- the working directory for files outside a repo) and closes the window once
-- lazygit exits.

local M = {}

function M.open()
	if vim.fn.executable("lazygit") ~= 1 then
		vim.notify("lazygit is not installed", vim.log.levels.ERROR)
		return
	end

	local width = math.floor(vim.o.columns * 0.9)
	local height = math.floor(vim.o.lines * 0.9)
	local buf = vim.api.nvim_create_buf(false, true)
	local win = vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		width = width,
		height = height,
		row = math.floor((vim.o.lines - height) / 2),
		col = math.floor((vim.o.columns - width) / 2),
		style = "minimal",
		border = "rounded",
	})

	local function close()
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
	end

	vim.fn.termopen("lazygit", {
		cwd = vim.fs.root(0, ".git") or vim.uv.cwd(),
		on_exit = close,
	})

	vim.keymap.set("n", "q", close, { buffer = buf, desc = "Close lazygit" })

	vim.cmd.startinsert()
end

return M
