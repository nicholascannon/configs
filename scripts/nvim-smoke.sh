#!/bin/bash
# Headless boot + plugin sync of the nvim package. Use as a pre-commit gate
# (see .githooks/pre-commit) or standalone before committing nvim changes.
#
# Headless nvim exits 0 even when the config errors, so the real check is
# matching error output: "Error in <file>:", E-codes, and lazy.nvim's
# "Failed to run ...". No false positives on a clean boot.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NVIM_CONFIG="$REPO_DIR/packages/nvim/.config/nvim"

output="$(mktemp)"
trap 'rm -f "$output"' EXIT

if ! nvim --headless -u "$NVIM_CONFIG/init.lua" "+Lazy! sync" +qa >"$output" 2>&1; then
  cat "$output"
  echo "nvim smoke test: headless boot crashed" >&2
  exit 1
fi

if grep -inE 'error|failed|E[0-9]{3}' "$output"; then
  echo "nvim smoke test: errors during headless boot (above)" >&2
  exit 1
fi

echo "nvim smoke test passed"
