-- Commit the staged changes with `message` via `git commit -F -`.
local function commit_with(message)
	vim.system({ "git", "commit", "-F", "-" }, { stdin = message }, function(res)
		vim.schedule(function()
			if res.code == 0 then
				vim.notify("Committed", vim.log.levels.INFO)
			else
				vim.notify("git commit failed: " .. res.stderr, vim.log.levels.ERROR)
			end
		end)
	end)
end

-- Generate a commit message from the staged diff (Copilot's "Commit" prompt)
-- and, after a manual review, commit with it. Requires staged changes.
local function copilot_commit()
	local close_spinner = require("lib.spinner").start("Generating commit message...")

	-- CopilotChat swallows ask() errors when headless (they only land in
	-- :messages), so the callback may never fire. The watchdog makes that
	-- visible instead of leaving the spinner running forever.
	local watchdog = vim.uv.new_timer()
	watchdog:start(
		90 * 1000,
		0,
		vim.schedule_wrap(function()
			close_spinner()
			vim.notify(
				"copilot_commit: generation failed or timed out — check :messages",
				vim.log.levels.ERROR
			)
		end)
	)

	local prompt = require("CopilotChat.config.prompts").Commit
	require("CopilotChat").ask(
		prompt.prompt,
		vim.tbl_extend("force", prompt, {
			headless = true,
			-- 'auto' never goes stale, unlike pinned model names that break with
			-- an invisible "Model not found" when Copilot renames them.
			model = "auto",
			callback = function(response)
				vim.schedule(function()
					watchdog:stop()
					watchdog:close()
					close_spinner()
					local content = response.content
					local message = vim.trim(content:match("```gitcommit\n(.-)\n```") or content)
					if message == "" then
						vim.notify(
							"copilot_commit: no commit message generated",
							vim.log.levels.ERROR
						)
						return
					end
					-- confirm renders the full multi-line message in the dialog itself,
					-- which is all the review this flow needs.
					if
						vim.fn.confirm("Commit with this message?\n\n" .. message, "&Yes\n&No", 2)
						~= 1
					then
						return
					end
					commit_with(message)
				end)
			end,
		})
	)
end

return {
	-- GitHub Copilot (inline ghost text). <Tab> accepts the suggestion (cmp
	-- menu is on arrow keys). First use needs `:Copilot auth` (device login;
	-- uses the Copilot seat, no API key).
	{
		"zbirenbaum/copilot.lua",
		event = "InsertEnter",
		cmd = "Copilot",
		opts = {
			suggestion = {
				enabled = true,
				auto_trigger = true,
				-- Default true: <Tab> with no suggestion showing requests one instead
				-- of inserting a tab, so <Tab> is swallowed whenever Copilot is idle.
				trigger_on_accept = false,
				keymap = {
					accept = "<Tab>",
					dismiss = "<C-]>",
					next = "<M-]>",
					prev = "<M-[>",
				},
			},
			panel = { enabled = false },
			filetypes = { ["*"] = true },
		},
	},

	-- Copilot Chat: same seat as copilot.lua above. :GenCommit generates a commit
	-- message from the staged diff and, after a manual confirm, commits with it —
	-- same UX as Zed's commit-message button.
	{
		"CopilotC-Nvim/CopilotChat.nvim",
		branch = "main",
		dependencies = { "zbirenbaum/copilot.lua", "nvim-lua/plenary.nvim" },
		cmd = "CopilotChat",
		init = function()
			vim.api.nvim_create_user_command("GenCommit", copilot_commit, {
				desc = "Copilot: generate + confirm commit",
			})
		end,
		opts = {},
	},
}
