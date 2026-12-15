return {
	{
		"lewis6991/gitsigns.nvim",
		event = { "BufReadPre", "BufNewFile" },
		opts = {
			signs = {
				add = { text = "▎" },
				change = { text = "▎" },
				delete = { text = "" },
				topdelete = { text = "" },
				changedelete = { text = "▎" },
				untracked = { text = "▎" },
			},
			on_attach = function(buffer)
				local gs = package.loaded.gitsigns
				local function map(mode, lhs, rhs, desc)
					vim.keymap.set(mode, lhs, rhs, { buffer = buffer, desc = desc })
				end

				map("n", "]c", function()
					if vim.v.count > 0 then
						gs.nav_hunk("count", { count = vim.v.count })
					else
						gs.nav_hunk("next")
					end
				end, "Next git hunk")
				map("n", "[c", function()
					if vim.v.count > 0 then
						gs.nav_hunk("count", { count = -vim.v.count })
					else
						gs.nav_hunk("prev")
					end
				end, "Previous git hunk")

				map("n", "<leader>gs", gs.stage_hunk, "Stage hunk")
				map("n", "<leader>gr", gs.reset_hunk, "Reset hunk")
				map("n", "<leader>gu", gs.undo_stage_hunk, "Undo stage hunk")
				map("n", "<leader>gp", gs.preview_hunk, "Preview hunk")
				map("n", "<leader>gd", gs.diffthis, "Diff this file")
				map("n", "<leader>gD", function()
					gs.diffthis("~")
				end, "Diff against HEAD~")
				map("v", "<leader>gs", function()
					gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
				end, "Stage selection")
				map("v", "<leader>gr", function()
					gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
				end, "Reset selection")
			end,
		},
	},
}
