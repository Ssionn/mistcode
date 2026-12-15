-- Inline git blame.
--
-- Shows "author, when (hash): summary" as virtual text at the end of the
-- current line and follows the cursor while toggled on.
--
-- The buffer is blamed in a single `git blame --line-porcelain` call and the
-- result is cached per line, so moving the cursor costs no process. The buffer's
-- contents are piped in via `--contents -` instead of letting git read from
-- disk, so unsaved edits are attributed the way `git blame` would attribute the
-- working tree (new lines get "Not Committed Yet").

local M = {}

local ns = vim.api.nvim_create_namespace("inline_blame")
local cache = {} -- bufnr -> { [lnum] = string }
local enabled = false
local timer = assert(vim.uv.new_timer())

-- Colorschemes may define this; the link is only a fallback.
vim.api.nvim_set_hl(0, "InlineBlame", { link = "Comment", default = true })

local AGE_UNITS = {
	{ 31536000, "y" },
	{ 2592000, "mo" },
	{ 604800, "w" },
	{ 86400, "d" },
	{ 3600, "h" },
	{ 60, "m" },
}

local function age(timestamp)
	local seconds = math.max(os.time() - timestamp, 0)
	for _, unit in ipairs(AGE_UNITS) do
		if seconds >= unit[1] then
			return string.format("%d%s ago", math.floor(seconds / unit[1]), unit[2])
		end
	end
	return "just now"
end

local function truncate(text, width)
	if vim.fn.strchars(text) <= width then
		return text
	end
	return vim.fn.strcharpart(text, 0, width - 1) .. "…"
end

---Blame the whole buffer and cache one display string per line.
local function blame(buf)
	cache[buf] = nil
	if vim.bo[buf].buftype ~= "" then
		return
	end
	local path = vim.api.nvim_buf_get_name(buf)
	local root = path ~= "" and vim.fs.root(buf, ".git")
	if not root then
		return
	end
	local rel = vim.fs.relpath(root, vim.uv.fs_realpath(path) or path) or path

	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	-- systemlist() does not terminate its input with a newline. Without one, git
	-- compares the last line against the blob's trailing newline, decides the
	-- line was modified, and the final line always reads as uncommitted.
	if vim.bo[buf].endofline then
		lines[#lines + 1] = ""
	end

	local out = vim.fn.systemlist(
		{ "git", "-C", root, "blame", "--line-porcelain", "--contents", "-", "--", rel },
		lines
	)
	if vim.v.shell_error ~= 0 then
		return
	end

	local entries, lnum, author, when, summary, hash, uncommitted = {}, nil, nil, nil, nil, nil, false
	for _, line in ipairs(out) do
		-- `<sha> <orig> <final> [<count>]`. The count is only written on the
		-- first line of a group, so continuation lines have three fields.
		local sha, final = line:match("^(%x+) %d+ (%d+)%s*%d*$")
		if final then
			lnum, author, when, summary = tonumber(final), nil, nil, nil
			-- porcelain always reports the full object id (--abbrev is ignored),
			-- so shorten it the way `git log --oneline` does.
			hash = sha:sub(1, 7)
			-- `--contents -` credits lines that have no commit yet to a synthetic
			-- "External file" author; the all-zero object id is the reliable
			-- signal that no commit owns the line.
			uncommitted = sha:match("^0+$") ~= nil
		elseif line:sub(1, 7) == "author " then
			author = line:sub(8)
		elseif line:sub(1, 12) == "author-time " then
			when = tonumber(line:sub(13))
		elseif line:sub(1, 8) == "summary " then
			summary = line:sub(9)
		elseif line:sub(1, 1) == "\t" and lnum then
			if uncommitted then
				entries[lnum] = "Not committed yet"
			else
				local text = string.format(
					"%s, %s (%s)",
					author or "?",
					age(when or os.time()),
					hash or "?"
				)
				if summary and summary ~= "" then
					text = text .. ": " .. truncate(summary, 60)
				end
				entries[lnum] = text
			end
		end
	end
	cache[buf] = entries
end

local function render(buf)
	if not vim.api.nvim_buf_is_valid(buf) then
		return
	end
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	if not enabled or vim.api.nvim_get_current_buf() ~= buf then
		return
	end
	if not cache[buf] then
		blame(buf)
	end
	local lnum = vim.api.nvim_win_get_cursor(0)[1]
	-- the cursor can report line 0 before the first redraw
	if lnum < 1 then
		return
	end
	local text = cache[buf] and cache[buf][lnum]
	if not text then
		return
	end
	vim.api.nvim_buf_set_extmark(buf, ns, lnum - 1, 0, {
		virt_text = { { "  " .. text, "InlineBlame" } },
		virt_text_pos = "eol",
	})
end

---Coalesce the bursts of changes that normal-mode editing produces.
local function refresh(buf)
	timer:stop()
	timer:start(150, 0, vim.schedule_wrap(function()
		if vim.api.nvim_buf_is_valid(buf) then
			render(buf)
		end
	end))
end

local function clear_all()
	timer:stop()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(buf) then
			vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
		end
	end
end

function M.toggle()
	enabled = not enabled
	local group = vim.api.nvim_create_augroup("inline_blame", { clear = true })

	if not enabled then
		clear_all()
		return
	end

	vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufEnter" }, {
		group = group,
		callback = function()
			render(vim.api.nvim_get_current_buf())
		end,
	})
	vim.api.nvim_create_autocmd({ "TextChanged", "InsertLeave", "BufWritePost" }, {
		group = group,
		callback = function(args)
			cache[args.buf] = nil
			refresh(args.buf)
		end,
	})

	local buf = vim.api.nvim_get_current_buf()
	render(buf)
	if not cache[buf] then
		vim.notify("No git blame available for this buffer", vim.log.levels.WARN)
	end
end

return M
