#!/bin/bash
# Headless boot + plugin restore of the nvim package. Use as a pre-commit gate
# (see .githooks/pre-commit) or standalone before committing nvim changes.
#
# Uses "Lazy! restore" (install missing plugins at the lockfile's commits)
# rather than "sync": sync updates plugins and rewrites lazy-lock.json, which
# dirties the tree on every commit, and prints upstream commit subjects that
# can contain words like "error".
#
# Headless nvim exits 0 even when the config errors, so the real check is
# matching error output: "Error in <file>:", "Error executing", E-codes, and
# lazy.nvim's "Failed to run ...". Matching is case-sensitive and anchored to
# those forms so plugin changelog text can't trigger it.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NVIM_CONFIG="$REPO_DIR/packages/nvim/.config/nvim"

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
output="$scratch/output"

if ! nvim --headless -u "$NVIM_CONFIG/init.lua" "+Lazy! restore" +qa >"$output" 2>&1; then
  cat "$output"
  echo "nvim smoke test: headless boot crashed" >&2
  exit 1
fi

mkdir "$scratch/project"
if ! (
  cd "$scratch"
  EXPECTED_TREE_ROOT="$(pwd -P)/project" nvim --headless -i NONE -u "$NVIM_CONFIG/init.lua" project \
    -c 'execute "normal \<C-n>"' \
    -c 'lua local root = require("nvim-tree.core").get_cwd(); if root ~= vim.env.EXPECTED_TREE_ROOT then print("Expected the tree to use the directory argument, got " .. tostring(root)); vim.cmd.cquit() end' \
    +qa
) >>"$output" 2>&1; then
  cat "$output"
  echo "nvim smoke test: directory launch failed" >&2
  exit 1
fi

if grep -nE 'Error in |Error executing|Failed to run|E[0-9]{3,4}:' "$output"; then
  echo "nvim smoke test: errors during headless boot (above)" >&2
  exit 1
fi

# Soft gate: stylua comes from mason (~/.local/share/nvim/mason/bin, not on
# the shell PATH) or brew; skip if neither is present (fresh machine).
stylua_bin="$(command -v stylua || true)"
if [ -z "$stylua_bin" ] && [ -x "$HOME/.local/share/nvim/mason/bin/stylua" ]; then
	stylua_bin="$HOME/.local/share/nvim/mason/bin/stylua"
fi
if [ -n "$stylua_bin" ]; then
	if ! "$stylua_bin" --check "$NVIM_CONFIG"; then
		echo "nvim smoke test: stylua --check failed (run stylua in $NVIM_CONFIG)" >&2
		exit 1
	fi
fi

echo "nvim smoke test passed"
