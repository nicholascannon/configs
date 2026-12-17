-- Command-line spinner shown while waiting on the LLM. Returns a closer.
local function start_spinner(text)
	local frames = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
	local frame = 0
	local timer = vim.uv.new_timer()
	timer:start(
		0,
		80,
		vim.schedule_wrap(function()
			frame = (frame % #frames) + 1
			vim.api.nvim_echo({ { frames[frame] .. " " .. text } }, false, {})
		end)
	)
	return function()
		timer:stop()
		timer:close()
		vim.api.nvim_echo({ { "" } }, false, {})
	end
end

-- Generate a commit message from the staged diff (Copilot's "Commit" prompt)
-- and, after a manual confirm, commit with it. Requires staged changes.
local function copilot_commit()
	local close_spinner = start_spinner("Generating commit message...")
	local prompt = require("CopilotChat.config.prompts").Commit
	require("CopilotChat").ask(
		prompt.prompt,
		vim.tbl_extend("force", prompt, {
			headless = true,
			-- Fixed to a fast/cheap model regardless of whatever the interactive
			-- chat is set to — see `:CopilotChatModels` for the full name list.
			model = "gemini-3.8-flash",
			callback = function(response)
				vim.schedule(function()
					close_spinner()
					local content = response.content
					local message = vim.trim(content:match("```gitcommit\n(.-)\n```") or content)
					if message == "" then
						vim.notify("copilot_commit: no commit message generated", vim.log.levels.ERROR)
						return
					end
					if vim.fn.confirm("Commit with this message?\n\n" .. message, "&Yes\n&No", 2) ~= 1 then
						return
					end
					local result = vim.system({ "git", "commit", "-F", "-" }, { stdin = message }):wait()
					if result.code == 0 then
						vim.notify("Committed")
					else
						vim.notify("git commit failed: " .. result.stderr, vim.log.levels.ERROR)
					end
				end)
			end,
		})
	)
end

return {
	-- Completion (replaces coc pum). Pinned to v1: v2 is pre-release with
	-- breaking changes. v1 releases ship a prebuilt fuzzy-matcher binary, so no
	-- Rust toolchain is needed.
	{
		"saghen/blink.cmp",
		version = "1.*",
		-- BufReadPre/BufNewFile (not just InsertEnter): blink registers its
		-- completion capabilities via vim.lsp.config("*") when it loads, which
		-- must happen before LSP clients start at the first file's FileType.
		event = { "BufReadPre", "BufNewFile", "InsertEnter" },
		opts = {
			-- Navigate the LSP menu with arrows; <CR> confirms only an explicitly
			-- selected item. <Tab> is left unbound so Copilot (when enabled) can use
			-- it to accept ghost text.
			keymap = {
				preset = "none",
				["<Down>"] = { "select_next", "fallback" },
				["<Up>"] = { "select_prev", "fallback" },
				["<C-n>"] = { "select_next", "fallback" },
				["<C-p>"] = { "select_prev", "fallback" },
				["<C-y>"] = { "select_and_accept", "fallback" },
				["<C-e>"] = { "cancel", "fallback" },
				["<CR>"] = { "accept", "fallback" },
			},
			completion = { list = { selection = { preselect = false } } },
			sources = { default = { "lsp", "path", "buffer" } },
			cmdline = { enabled = false },
		},
	},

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
