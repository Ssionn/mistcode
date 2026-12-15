-- A small RPC endpoint so external tools (OpenCode) can open files in this Neovim.
--
-- Each running Neovim starts a Unix socket under the state directory and writes
-- a JSON registration next to it. `nvim-open` picks the matching live instance
-- and asks it to open the file in the editor window the user is working in.

local M = {}

local state_dir = vim.fs.joinpath(vim.fn.stdpath("state"), "opencode")
local instances_dir = vim.fs.joinpath(state_dir, "instances")
local pid = vim.fn.getpid()
local socket_path = vim.fs.joinpath(state_dir, ("nvim-%d.sock"):format(pid))
local meta_path = vim.fs.joinpath(instances_dir, ("%d.json"):format(pid))
local started = os.time()

M.socket = nil
M.last_editor_win = nil

local function is_editor_win(win)
	if not win or not vim.api.nvim_win_is_valid(win) then
		return false
	end
	if vim.api.nvim_win_get_config(win).relative ~= "" then
		return false
	end
	local buf = vim.api.nvim_win_get_buf(win)
	local ft = vim.bo[buf].filetype
	if vim.b[buf].opencode_panel or vim.b[buf].opencode_page or ft == "opencode_chat" or ft == "snacks_terminal" or ft:match("^snacks_") or ft == "qf" then
		return false
	end
	return true
end

local function remember_win()
	local win = vim.api.nvim_get_current_win()
	if is_editor_win(win) then
		M.last_editor_win = win
	end
end

function M.editor_window()
	if M.last_editor_win and is_editor_win(M.last_editor_win) then
		return M.last_editor_win
	end
	local current = vim.api.nvim_get_current_win()
	if is_editor_win(current) then
		return current
	end
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if is_editor_win(win) then
			return win
		end
	end
	return current
end

local function write_meta()
	if not M.socket then
		return
	end
	vim.fn.mkdir(instances_dir, "p")
	local data = {
		pid = pid,
		socket = M.socket,
		cwd = vim.fn.getcwd(),
		active = os.time(),
		started = started,
	}
	local ok, encoded = pcall(vim.json.encode, data)
	if not ok then
		return
	end
	local file = io.open(meta_path, "w")
	if file then
		file:write(encoded)
		file:close()
	end
end

function M.setup()
	if M.socket then
		return
	end
	vim.fn.mkdir(instances_dir, "p")
	pcall(os.remove, socket_path)
	local ok, address = pcall(vim.fn.serverstart, socket_path)
	if not ok or type(address) ~= "string" or address == "" then
		return
	end
	M.socket = address
	write_meta()

	local group = vim.api.nvim_create_augroup("mistcode.nvim_server", { clear = true })
	vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter" }, {
		group = group,
		callback = remember_win,
	})
	vim.api.nvim_create_autocmd({ "FocusGained", "VimResume", "DirChanged" }, {
		group = group,
		callback = write_meta,
	})
	vim.api.nvim_create_autocmd("VimLeavePre", {
		group = group,
		callback = function()
			pcall(os.remove, meta_path)
			pcall(os.remove, socket_path)
		end,
	})
	remember_win()
end

return M
