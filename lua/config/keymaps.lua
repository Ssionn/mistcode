local map = vim.keymap.set

local function snacks()
	return require("snacks")
end

-- General
map("n", "<leader>so", ":update<CR> :source<CR>", { desc = "Save and source buffer" })
map("n", "<leader>u", "<C-r>", { desc = "Redo" })
map("n", "<leader>k", ":noh<CR>", { desc = "Clear search highlighting" })

-- Selected indentation stays selected
map("v", "<", "<gv")
map("v", ">", ">gv")

-- Paste without overwriting the clipboard register
map("x", "p", '"_dP')

-- Centered scrolling and search
map("n", "<C-d>", "<C-d>zz")
map("n", "<C-u>", "<C-u>zz")
map("n", "n", "nzzzv")
map("n", "N", "Nzzzv")

-- Move selected lines without losing the selection
map("v", "JJ", ":m '>+1<CR>gv=gv")
map("v", "KK", ":m '<-2<CR>gv=gv")

-- Join lines with the cursor staying put
map("n", "J", "mzJ`z")

-- Formatting
map({ "n", "v" }, "<leader>p", function()
	require("conform").format({ async = true, lsp_format = "fallback" })
end, { desc = "Format buffer" })

-- File tree
map("n", "-", function()
	snacks().explorer()
end, { desc = "Toggle file tree" })
map("n", "<leader>e", function()
	snacks().explorer()
end, { desc = "Toggle file tree" })
map("n", "<leader>E", function()
	snacks().explorer.reveal()
end, { desc = "Reveal current file in tree" })

-- Pickers
map("n", "<leader>ff", function()
	snacks().picker.files()
end, { desc = "Find files" })
map("n", "<leader>bb", function()
	snacks().picker.buffers()
end, { desc = "Find buffers" })
map("n", "<leader>fg", function()
	snacks().picker.grep()
end, { desc = "Live grep" })
map("n", "<leader>hh", function()
	snacks().picker.help()
end, { desc = "Search help" })
map("n", "<leader>hb", function()
	require("mistcode.blade").docs()
end, { desc = "Laravel Blade docs" })
map("n", "<leader>hv", function()
	require("mistcode.blade_vars").inspect()
end, { desc = "Blade variable origins" })
map("n", "<leader>mv", function()
	require("mistcode.markdown").toggle()
end, { desc = "Toggle Markdown view" })
map("n", "<leader>fr", function()
	snacks().picker.recent()
end, { desc = "Recent files" })
map("n", "<leader>fd", function()
	snacks().picker.diagnostics()
end, { desc = "Search diagnostics" })
map("n", "<leader>fs", function()
	snacks().picker.lsp_symbols()
end, { desc = "Document symbols" })

-- Toggle terminal
map("n", "<leader>tt", function()
	snacks().terminal()
end, { desc = "Toggle terminal" })

-- Toggle light/dark appearance
map("n", "<leader>cb", function()
	vim.o.background = vim.o.background == "dark" and "light" or "dark"
	vim.notify("Mistcode " .. vim.o.background .. " mode", vim.log.levels.INFO)
end, { desc = "Toggle background" })
map("n", "<leader>ct", function()
	require("mistcode.themes").select()
end, { desc = "Change theme" })

-- Close the current buffer, showing the dashboard when the last one closes
local function close_buffer_safe()
	local bufs = vim.tbl_filter(function(buf)
		return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buflisted
	end, vim.api.nvim_list_bufs())

	if #bufs > 1 then
		vim.cmd("bd")
		return
	end

	local buf = vim.api.nvim_get_current_buf()
	if #bufs == 0 or not vim.bo[buf].buflisted then
		return
	end
	if vim.bo[buf].modified then
		vim.notify("Cannot close the last buffer with unsaved changes", vim.log.levels.WARN)
		return
	end

	local win = vim.api.nvim_get_current_win()
	vim.cmd("bwipeout " .. buf)
	local fresh = vim.api.nvim_win_get_buf(win)

	-- Match the startup dashboard: hide tabline/statusline until it closes.
	local showtabline, laststatus = vim.o.showtabline, vim.o.laststatus
	vim.o.showtabline, vim.o.laststatus = 0, 0
	local ok, dashboard = pcall(snacks().dashboard, { buf = fresh, win = win })
	if not ok then
		vim.o.showtabline, vim.o.laststatus = showtabline, laststatus
		vim.notify(tostring(dashboard), vim.log.levels.ERROR)
		return
	end

	local restored = false
	local group = vim.api.nvim_create_augroup("mistcode.dashboard", { clear = true })
	local function restore()
		if restored then
			return
		end
		restored = true
		vim.schedule(function()
			if vim.o.showtabline == 0 then
				vim.o.showtabline = showtabline
			end
			if vim.o.laststatus == 0 then
				vim.o.laststatus = laststatus
			end
			pcall(vim.api.nvim_del_augroup_by_id, group)
		end)
	end
	vim.api.nvim_create_autocmd({ "BufWipeout", "BufDelete" }, {
		group = group,
		buffer = dashboard.buf,
		once = true,
		callback = restore,
	})
	vim.api.nvim_create_autocmd("WinEnter", {
		group = group,
		callback = function()
			local current = vim.api.nvim_get_current_win()
			local is_float = vim.api.nvim_win_get_config(current).relative ~= ""
			if not is_float and vim.api.nvim_win_get_buf(current) ~= dashboard.buf then
				restore()
			end
		end,
	})
end

map("n", "<leader>w", close_buffer_safe, { desc = "Close buffer" })

-- Git pickers
map("n", "<leader>gS", function()
	snacks().picker.git_status()
end, { desc = "Git status" })
map("n", "<leader>gl", function()
	snacks().picker.git_log()
end, { desc = "Git log" })
map("n", "<leader>gB", function()
	require("mistcode.branches").select()
end, { desc = "Branch selector" })

-- Toggle diagnostic list
local function toggle_diagnostics()
	local qf_exists = false
	for _, win in pairs(vim.fn.getwininfo()) do
		if win["quickfix"] == 1 then
			qf_exists = true
		end
	end
	if qf_exists then
		vim.cmd("cclose")
	else
		vim.diagnostic.setqflist({
			format = function(diagnostic)
				local name = vim.api.nvim_buf_get_name(diagnostic.bufnr)
				local msg = tostring(diagnostic.message or "")
				if name:find("_laravel_idea", 1, true) or msg:find("_laravel_idea", 1, true) or msg:find("LaravelIdea", 1, true) then
					return nil
				end
				return diagnostic.message
			end,
		})
	end
end

map("n", "<leader>q", toggle_diagnostics, { desc = "Toggle diagnostics list" })

-- Quickfix / location lists
--
-- The LSP location handlers (`gd`, `gr`, `gi`, ...) fill the quickfix list and
-- open it with `botright copen`. Picking an entry jumps to the location but
-- leaves that window behind, so close it once the jump has happened.
local qf_group = vim.api.nvim_create_augroup("mistcode.quickfix", { clear = true })
vim.api.nvim_create_autocmd("FileType", {
	group = qf_group,
	pattern = "qf",
	callback = function(event)
		local function select_entry()
			local list_win = vim.api.nvim_get_current_win()
			vim.api.nvim_feedkeys(
				vim.api.nvim_replace_termcodes("<CR>", true, false, true),
				"nx",
				false
			)
			if vim.api.nvim_win_is_valid(list_win) and vim.api.nvim_get_current_win() ~= list_win then
				vim.api.nvim_win_close(list_win, true)
			end
		end

		vim.keymap.set("n", "<CR>", select_entry, { buffer = event.buf, desc = "Jump to entry and close list" })
		vim.keymap.set("n", "o", select_entry, { buffer = event.buf, desc = "Jump to entry and close list" })
	end,
})

-- Inline git blame
map("n", "<leader>gb", require("inline_blame").toggle, { desc = "Toggle inline git blame" })

-- Lazygit
map("n", "<leader>lg", require("lazygit").open, { desc = "Open lazygit" })

-- Plugin manager
map("n", "<leader>lz", "<cmd>Lazy<cr>", { desc = "Open Lazy" })

-- Zen mode (hide chrome for focus)
map("n", "<leader>zz", function()
	snacks().zen()
end, { desc = "Toggle zen mode" })

-- Command palette (OpenCode + editor actions) and OpenCode side panel
map("n", "<leader>a", function()
	require("mistcode.command_palette").open()
end, { desc = "Command palette" })
map("n", "<leader>o", function()
	require("mistcode.opencode").palette()
end, { desc = "Command palette" })
map("n", "<leader>O", function()
	require("mistcode.opencode").toggle()
end, { desc = "Toggle OpenCode panel" })
