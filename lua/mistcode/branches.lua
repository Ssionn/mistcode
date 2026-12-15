-- Mistcode-styled git branch selector, styled after PhpStorm's branch widget.
--
-- Opens a compact picker with the current branch, recently checked-out
-- branches, local branches (with upstream tracking) and remote branches (that
-- don't exist locally yet). Supports switching, creating, deleting and fetching
-- branches. Also handles dirty working trees by offering to stash and switch.

local M = {}

local function notify(message, level)
	vim.notify("Branches: " .. message, level or vim.log.levels.INFO)
end

local function snacks()
	return require("snacks")
end

local function git(args, cwd, timeout)
	local cmd = { "git", "-C", cwd }
	vim.list_extend(cmd, args)
	local res = vim.system(cmd, { text = true, env = { GIT_TERMINAL_PROMPT = "0" } }):wait(timeout or 10000)
	if not res then
		return nil, "git timed out"
	end
	local out = (res.stdout or ""):gsub("\n+$", "")
	local err = (res.stderr or ""):gsub("%s+$", "")
	if res.code ~= 0 then
		return nil, err ~= "" and err or ("git exited with " .. tostring(res.code))
	end
	return out, err
end

local function git_root()
	local file = vim.api.nvim_buf_get_name(0)
	local start = file ~= "" and vim.fs.dirname(file) or nil
	if not start or start == "" or vim.fn.isdirectory(start) ~= 1 then
		start = vim.fn.getcwd()
	end
	local root = vim.fs.root(start, { ".git" })
	if root then
		return vim.fs.normalize(root)
	end
	local out = git({ "rev-parse", "--show-toplevel" }, start, 3000)
	if out and out ~= "" then
		return vim.fs.normalize(out)
	end
end

local function current_branch(root)
	local out = git({ "branch", "--show-current" }, root, 3000)
	if out and out ~= "" then
		return out
	end
end

local function parse_local_branches(root)
	local out = git({
		"for-each-ref",
		"refs/heads",
		"--sort=-committerdate",
		"--format=%(refname:short)%09%(upstream:short)%09%(upstream:track)%09%(committerdate:unix)%09%(contents:subject)",
	}, root, 5000) or ""
	local branches = {}
	for line in out:gmatch("[^\n]+") do
		local parts = vim.split(line, "\t", { plain = true, trimempty = false })
		local name = parts[1] or ""
		if name ~= "" then
			local track = parts[3] or ""
			local ahead = tonumber(track:match("ahead (%d+)")) or 0
			local behind = tonumber(track:match("behind (%d+)")) or 0
			branches[#branches + 1] = {
				kind = "local",
				branch = name,
				local_name = name,
				upstream = parts[2] or "",
				ahead = ahead,
				behind = behind,
				gone = track:find("gone", 1, true) ~= nil,
				time = tonumber(parts[4]) or 0,
				subject = vim.trim(table.concat(parts, "\t", 5)),
			}
		end
	end
	return branches
end

local function parse_remote_branches(root)
	local out = git({
		"for-each-ref",
		"refs/remotes",
		"--sort=-committerdate",
		"--format=%(refname:short)%09%(committerdate:unix)%09%(contents:subject)%09%(symref)",
	}, root, 5000) or ""
	local branches = {}
	for line in out:gmatch("[^\n]+") do
		local parts = vim.split(line, "\t", { plain = true, trimempty = false })
		local name = parts[1] or ""
		local symref = parts[4] or ""
		local short = name:match("^[^/]+/(.+)$")
		if name ~= "" and symref == "" and short and short ~= "HEAD" then
			branches[#branches + 1] = {
				kind = "remote",
				branch = name,
				local_name = short,
				time = tonumber(parts[2]) or 0,
				subject = vim.trim(table.concat(parts, "\t", 3)),
			}
		end
	end
	return branches
end

local function worktree_map(root)
	local out = git({ "worktree", "list", "--porcelain" }, root, 5000) or ""
	local map = {}
	local path
	for line in out:gmatch("[^\n]+") do
		if line:match("^worktree ") then
			path = vim.fs.normalize(line:sub(10))
		elseif line:match("^branch refs/heads/") and path then
			map[line:sub(19)] = path
		end
	end
	return map
end

local function recent_branches(root, locals, current)
	local names = {}
	for _, branch in ipairs(locals) do
		names[branch.branch] = true
	end
	local out = git({ "reflog", "-n", "200", "--format=%gs" }, root, 3000) or ""
	local recent, seen = {}, {}
	if current then
		seen[current] = true
	end
	for line in out:gmatch("[^\n]+") do
		local from, to = line:match("^checkout: moving from (.-) to (.+)$")
		if from then
			for _, candidate in ipairs({ from, to }) do
				if names[candidate] and not seen[candidate] then
					seen[candidate] = true
					recent[#recent + 1] = candidate
				end
			end
		end
		if #recent >= 5 then
			break
		end
	end
	return recent, seen
end

local function collect_items(root)
	local current = current_branch(root)
	local detached
	if not current then
		detached = git({ "rev-parse", "--short", "HEAD" }, root, 3000) or "HEAD"
	end
	local locals = parse_local_branches(root)
	local remotes = parse_remote_branches(root)
	local worktrees = worktree_map(root)
	local recent, recent_seen = recent_branches(root, locals, current)
	local local_by_name = {}
	for _, item in ipairs(locals) do
		local_by_name[item.branch] = item
	end
	for name, path in pairs(worktrees) do
		if local_by_name[name] and name ~= current then
			local_by_name[name].worktree = path
		end
	end

	local items = {}
	if current then
		local item = vim.deepcopy(local_by_name[current] or {
			branch = current,
			local_name = current,
			upstream = "",
			ahead = 0,
			behind = 0,
			gone = false,
			time = 0,
			subject = "",
		})
		item.kind = "current"
		item.current = true
		item.worktree = nil
		item.display = current
		items[#items + 1] = item
	else
		items[#items + 1] = {
			kind = "current",
			current = true,
			detached = true,
			branch = detached,
			display = "(detached @ " .. detached .. ")",
			time = 0,
			subject = "",
		}
	end
	for _, name in ipairs(recent) do
		local item = vim.deepcopy(local_by_name[name])
		if item then
			item.kind = "recent"
			item.display = item.branch
			items[#items + 1] = item
		end
	end
	for _, item in ipairs(locals) do
		if item.branch ~= current and not recent_seen[item.branch] then
			local copy = vim.deepcopy(item)
			copy.kind = "local"
			copy.display = copy.branch
			items[#items + 1] = copy
		end
	end
	for _, item in ipairs(remotes) do
		if not local_by_name[item.local_name] then
			local copy = vim.deepcopy(item)
			copy.kind = "remote"
			copy.display = copy.branch
			items[#items + 1] = copy
		end
	end

	for _, item in ipairs(items) do
		item.text = string.format("%s %s %s", item.kind, item.display or "", item.subject or "")
	end
	return items, current, detached
end

local function truncate_display(text, width)
	text = tostring(text or "")
	if vim.fn.strdisplaywidth(text) <= width then
		return text
	end
	local out, used = {}, 0
	for _, char in ipairs(vim.fn.split(text, "\\zs")) do
		local w = vim.fn.strdisplaywidth(char)
		if used + w > width - 1 then
			break
		end
		out[#out + 1] = char
		used = used + w
	end
	return table.concat(out) .. "…"
end

local function align(text, width, right)
	text = truncate_display(text, width)
	local pad = math.max(0, width - vim.fn.strdisplaywidth(text))
	local spaces = string.rep(" ", pad)
	return right and (spaces .. text) or (text .. spaces)
end

local function relative_time(unix)
	if type(unix) ~= "number" or unix <= 0 then
		return ""
	end
	local diff = math.max(0, os.time() - unix)
	if diff < 60 then
		return "now"
	end
	if diff < 3600 then
		return math.floor(diff / 60) .. "m ago"
	end
	if diff < 86400 then
		return math.floor(diff / 3600) .. "h ago"
	end
	if diff < 7 * 86400 then
		return math.floor(diff / 86400) .. "d ago"
	end
	return os.date("%b %d", unix)
end

local function tracking_chunks(item, width)
	local chunks = {}
	if item.kind == "remote" or item.detached then
		-- no tracking info for remote refs or detached HEAD
	elseif item.gone then
		chunks[#chunks + 1] = { "gone", "BranchSelectorGone" }
	elseif item.upstream and item.upstream ~= "" then
		if item.ahead == 0 and item.behind == 0 then
			chunks[#chunks + 1] = { "✓", "BranchSelectorSynced" }
		else
			if item.ahead > 0 then
				chunks[#chunks + 1] = { "↑" .. item.ahead, "BranchSelectorAhead" }
			end
			if item.ahead > 0 and item.behind > 0 then
				chunks[#chunks + 1] = { " " }
			end
			if item.behind > 0 then
				chunks[#chunks + 1] = { "↓" .. item.behind, "BranchSelectorBehind" }
			end
		end
	end
	if #chunks == 0 then
		return { { string.rep(" ", width) } }
	end
	local plain = {}
	for _, chunk in ipairs(chunks) do
		plain[#plain + 1] = chunk[1]
	end
	local used = vim.fn.strdisplaywidth(table.concat(plain))
	local pad = math.max(0, width - used)
	if pad > 0 then
		chunks[#chunks + 1] = { string.rep(" ", pad) }
	end
	return chunks
end

local function format_item(item)
	if not item then
		return {}
	end
	local icon, icon_hl, name_hl
	if item.kind == "current" then
		icon, icon_hl, name_hl = "●", "BranchSelectorIconCurrent", "BranchSelectorCurrentName"
	elseif item.kind == "recent" then
		icon, icon_hl, name_hl = "󰑮", "BranchSelectorIconRecent", "BranchSelectorRecentName"
	elseif item.kind == "remote" then
		icon, icon_hl, name_hl = "󰖟", "BranchSelectorIconRemote", "BranchSelectorRemoteName"
	else
		icon, icon_hl, name_hl = "", "BranchSelectorIconLocal", "BranchSelectorBranch"
	end
	local subject = item.subject
	if not subject or subject == "" then
		subject = "—"
	end
	local chunks = {
		{ align(icon, 2) .. " ", icon_hl },
		{ align(item.display or item.branch or "", 26), name_hl },
		{ item.worktree and "󰉋 " or "  ", "BranchSelectorWorktree" },
		{ " " },
	}
	vim.list_extend(chunks, tracking_chunks(item, 7))
	chunks[#chunks + 1] = { " ", nil }
	chunks[#chunks + 1] = { align(subject, 26), "BranchSelectorSubject" }
	chunks[#chunks + 1] = { " ", nil }
	chunks[#chunks + 1] = { align(relative_time(item.time), 8, true), "BranchSelectorTime" }
	return chunks
end

local function switch_command(kind, item, root)
	if kind == "remote" then
		local local_exists = git({ "show-ref", "--verify", "--quiet", "refs/heads/" .. item.local_name }, root, 3000) ~= nil
		if local_exists then
			return { "switch", item.local_name }, item.local_name, nil
		end
		return { "switch", "--track", "-c", item.local_name, item.branch }, item.local_name, item.branch
	end
	return { "switch", item.branch }, item.branch, nil
end

local function notify_switched(root, name, opts)
	opts = opts or {}
	local suffix = ""
	if opts.tracking then
		suffix = suffix .. " → " .. opts.tracking
	end
	if opts.stashed then
		suffix = suffix .. " (changes stashed)"
	elseif opts.dirty then
		suffix = suffix .. " (uncommitted changes kept)"
	end
	notify("Switched to " .. name .. suffix, vim.log.levels.INFO)
	pcall(vim.cmd, "checktime")
	pcall(vim.cmd, "redrawstatus")
	vim.api.nvim_exec_autocmds("User", {
		pattern = "MistcodeBranchChanged",
		data = { branch = name, cwd = root },
	})
end

local function switch_item(root, item)
	if not item or not item.branch then
		return
	end
	if item.kind == "current" then
		if item.detached then
			notify("Detached HEAD at " .. tostring(item.branch), vim.log.levels.INFO)
		end
		return
	end
	local target_branch = item.kind == "remote" and item.local_name or item.branch
	local worktrees = worktree_map(root)
	local wt = worktrees[target_branch]
	if wt and vim.fs.normalize(wt) ~= vim.fs.normalize(root) then
		notify(string.format("%s is checked out in worktree %s", target_branch, wt), vim.log.levels.WARN)
		return
	end

	local cmd, display, tracking = switch_command(item.kind, item, root)
	local dirty = (git({ "status", "--porcelain" }, root, 5000) or "") ~= ""
	local out, err = git(cmd, root, 15000)
	if out == nil then
		local conflict = err
			and (
				err:find("overwritten by checkout", 1, true)
				or err:find("would be overwritten", 1, true)
				or err:find("local changes", 1, true)
			)
		if conflict then
			snacks().picker.select({ "Stash changes and switch", "Cancel" }, {
				prompt = string.format("Switching to %s needs a clean tree", tostring(display)),
			}, function(_, idx)
				if idx ~= 1 then
					return
				end
				local stash_out, stash_err = git({
					"stash",
					"push",
					"--include-untracked",
					"-m",
					"mistcode: before switching to " .. tostring(display),
				}, root, 15000)
				if stash_out == nil then
					notify("Could not stash changes: " .. tostring(stash_err), vim.log.levels.ERROR)
					return
				end
				local out2, err2 = git(cmd, root, 15000)
				if out2 == nil then
					git({ "stash", "pop" }, root, 15000)
					notify("Could not switch branch: " .. tostring(err2), vim.log.levels.ERROR)
					return
				end
				notify_switched(root, display, { tracking = tracking, stashed = true })
			end)
			return
		end
		notify("Could not switch branch: " .. tostring(err), vim.log.levels.ERROR)
		return
	end
	notify_switched(root, display, { tracking = tracking, dirty = dirty })
end

local function create_branch(root, name, base_item)
	local valid, err = git({ "check-ref-format", "--branch", name }, root, 3000)
	if valid == nil then
		notify("Invalid branch name: " .. tostring(err), vim.log.levels.WARN)
		return false
	end
	local cmd = { "switch", "-c", name }
	local tracking
	if base_item and base_item.kind == "remote" then
		cmd = { "switch", "--track", "-c", name, base_item.branch }
		tracking = base_item.branch
	elseif base_item and base_item.kind ~= "current" and not base_item.detached then
		cmd[#cmd + 1] = base_item.branch
	end
	local out, switch_err = git(cmd, root, 15000)
	if out == nil then
		notify("Could not create branch: " .. tostring(switch_err), vim.log.levels.ERROR)
		return false
	end
	notify_switched(root, name, { tracking = tracking })
	return true
end

local function delete_branch(root, branch, force)
	local out, err = git({ "branch", force and "-D" or "-d", branch }, root, 10000)
	if out == nil then
		notify("Could not delete " .. branch .. ": " .. tostring(err), vim.log.levels.ERROR)
		return false
	end
	notify("Deleted branch " .. branch, vim.log.levels.INFO)
	return true
end

local function open_new_branch_prompt(root, base_item)
	local base_display
	if base_item and base_item.kind ~= "current" then
		base_display = base_item.branch
	else
		base_display = current_branch(root) or "HEAD"
	end
	if base_item and base_item.kind == "current" then
		base_item = nil
	end
	snacks().input({
		prompt = "New branch from " .. base_display,
		icon = " ",
	}, function(value)
		if value == nil then
			return
		end
		local name = vim.trim(value)
		if name == "" then
			return
		end
		vim.schedule(function()
			create_branch(root, name, base_item)
		end)
	end)
end

local function open_delete_prompt(root, item, reopen)
	local branch = item.branch
	snacks().picker.select({ "Delete branch (safe)", "Force delete", "Cancel" }, {
		prompt = string.format("Delete branch %q", branch),
	}, function(_, idx)
		if idx ~= 1 and idx ~= 2 then
			return
		end
		if delete_branch(root, branch, idx == 2) and reopen then
			M.select()
		end
	end)
end

local function fetch_remotes(root, reopen)
	notify("Fetching remote branches…", vim.log.levels.INFO)
	vim.system({ "git", "-C", root, "fetch", "--all", "--prune" }, {
		text = true,
		env = { GIT_TERMINAL_PROMPT = "0" },
	}, function(res)
		vim.schedule(function()
			if res.code ~= 0 then
				local msg = vim.trim((res.stderr or "") ~= "" and res.stderr or (res.stdout or ""))
				notify("Fetch failed: " .. msg, vim.log.levels.ERROR)
				return
			end
			notify("Remote branches fetched", vim.log.levels.INFO)
			if reopen then
				M.select()
			end
		end)
	end)
end

function M.select()
	local root = git_root()
	if not root then
		notify("Not inside a git repository", vim.log.levels.WARN)
		return
	end
	local _, current, detached = collect_items(root)
	local current_label = truncate_display(current or (detached and ("@" .. detached) or "HEAD"), 24)
	local title = string.format("Branches · %s   <C-a> new  <C-x> delete  <C-f> fetch", current_label)

	local function action_new(picker, item)
		picker:close()
		vim.schedule(function()
			open_new_branch_prompt(root, item)
		end)
	end

	local function action_delete(picker, item)
		if not item or not item.branch then
			return
		end
		if item.kind == "current" then
			notify("Cannot delete the current branch.", vim.log.levels.WARN)
			return
		end
		if item.kind == "remote" then
			notify("Only local branches can be deleted.", vim.log.levels.WARN)
			return
		end
		if item.worktree then
			notify(string.format("%s is checked out in worktree %s", item.branch, item.worktree), vim.log.levels.WARN)
			return
		end
		picker:close()
		vim.schedule(function()
			open_delete_prompt(root, item, true)
		end)
	end

	local function action_fetch(picker)
		picker:close()
		vim.schedule(function()
			fetch_remotes(root, true)
		end)
	end

	return snacks().picker.pick({
		title = title,
		prompt = " ",
		finder = function()
			local items = collect_items(root)
			return items or {}
		end,
		format = format_item,
		layout = { preset = "branches" },
		matcher = { sort_empty = false },
		actions = {
			branch_new = action_new,
			branch_delete = action_delete,
			branch_fetch = action_fetch,
		},
		win = {
			input = {
				keys = {
					["<C-a>"] = { "branch_new", mode = { "n", "i" }, desc = "New branch" },
					["<C-x>"] = { "branch_delete", mode = { "n", "i" }, desc = "Delete branch" },
					["<C-f>"] = { "branch_fetch", mode = { "n", "i" }, desc = "Fetch branches" },
				},
			},
		},
		confirm = function(picker, item)
			if not item then
				return
			end
			picker:close()
			if item.kind == "current" then
				if item.detached then
					notify("Detached HEAD at " .. tostring(item.branch), vim.log.levels.INFO)
				end
				return
			end
			vim.schedule(function()
				switch_item(root, item)
			end)
		end,
	})
end

function M.setup()
	vim.api.nvim_create_user_command("Branches", function()
		M.select()
	end, { desc = "Switch git branch", force = true })
end

-- Exposed for scripting / tests.
M._internal = {
	collect = collect_items,
	current = current_branch,
	git = git,
	git_root = git_root,
	switch_item = switch_item,
	create_branch = create_branch,
	delete_branch = delete_branch,
	open_delete_prompt = open_delete_prompt,
	open_new_branch_prompt = open_new_branch_prompt,
	fetch_remotes = fetch_remotes,
}

return M
