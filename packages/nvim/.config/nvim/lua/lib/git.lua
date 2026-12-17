local M = {}

-- Resolved here because vimscript functions can't run in vim.system callbacks.
local file_icon = vim.fn.nr2char(0xf15b)

-- origin/HEAD resolves to origin/main or origin/master per repo; the
-- merge-base keeps commits that landed on main after branching out of the count.
local stat_script = [[
	base=$(git symbolic-ref -q --short refs/remotes/origin/HEAD) || {
		for b in origin/main origin/master; do
			if git rev-parse -q --verify "$b" >/dev/null 2>&1; then
				base="$b"
				break
			fi
		done
	}
	[ -n "$base" ] || exit 0
	mb=$(git merge-base "$base" HEAD 2>/dev/null) || exit 0
	git diff --shortstat "$mb"
]]

local function parse_stat(out)
	local files = out:match("(%d+) files? changed")
	if not files then
		return { files = "", added = "", removed = "" }
	end
	return {
		files = file_icon .. " " .. files,
		added = "+" .. (out:match("(%d+) insertion") or "0"),
		removed = "-" .. (out:match("(%d+) deletion") or "0"),
	}
end

-- The repo's default branch: origin/HEAD, falling back to origin/main /
-- origin/master. Returns nil (after notifying) when none resolves.
function M.default_branch()
	local res = vim.system(
		{ "git", "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD" },
		{ text = true }
	):wait()
	local base = res.code == 0 and vim.trim(res.stdout or ""):gsub("^origin/", "") or ""
	if base == "" then
		for _, b in ipairs({ "main", "master" }) do
			local check = vim.system({ "git", "rev-parse", "--quiet", "--verify", "origin/" .. b })
				:wait()
			if check.code == 0 then
				base = b
				break
			end
		end
	end
	if base == "" then
		vim.notify("default_branch: no origin/HEAD or origin/{main,master}", vim.log.levels.ERROR)
		return nil
	end
	return base
end

-- Async branch-wide diff stat against the merge-base with the origin default
-- branch, so statusline redraws never wait on git.
function M.branch_stat(cwd, on_result)
	vim.system({ "sh", "-c", stat_script }, { cwd = cwd, text = true }, function(res)
		local stat = parse_stat(res.stdout or "")
		vim.schedule(function()
			on_result(stat)
		end)
	end)
end

return M
