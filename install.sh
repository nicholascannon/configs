#!/bin/bash
# Idempotent: safe to re-run on every machine whenever configs change.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

# Packages under packages/ that get symlinked into $HOME. ghostty lives outside
# $HOME and is linked separately.
STOW_PACKAGES=(agents claude codex git gnupg nvim p10k pi rex vscode zed zsh)

# Homebrew formulae the configs depend on.
BREW_PACKAGES=(
  stow            # symlinks packages/ into $HOME
  neovim
  bat
  fzf
  zoxide
  tree-sitter-cli # nvim-treesitter's main branch compiles parsers with it
  uv              # Codex config merge and aws-core's MCP server
  ripgrep
  jq
  imagemagick     # snacks.image converts/scales images with the magick CLI
  gh
  fnm             # node version manager, initialised in .zshrc
  tfswitch        # downloads and switches terraform versions on demand
  awscli
  typescript-language-server # required by Claude Code's typescript-lsp plugin
  gnupg          # commit signing
  pinentry-mac    # passphrase prompt gpg-agent uses (see packages/gnupg)
)

BREW_CASKS=(
  font-meslo-lg-nerd-font # used by ghostty, vscode and zed
)

# The Aero theme is not listed: it ships in packages/vscode as a local extension.
VSCODE_EXTENSIONS=(
  anthropic.claude-code
  bradlc.vscode-tailwindcss
  dbaeumer.vscode-eslint
  esbenp.prettier-vscode
  ezforo.copy-relative-path-and-line-numbers
  github.vscode-github-actions
  github.vscode-pull-request-github
  hashicorp.terraform
  mhutchie.git-graph
  pkief.material-icon-theme
  prisma.prisma
  redhat.vscode-yaml
  vitest.explorer
  vscodevim.vim
)

# Run in order; the label shown is the function name.
STEPS=(
  install_brew_packages
  clone_dependencies
  link_configs
  setup_codex
  link_ghostty_config
  install_vscode_extensions
  install_git_hooks
)

main() {
  local total=${#STEPS[@]} n=0 step
  hide_cursor_while_running
  for step in "${STEPS[@]}"; do
    n=$((n + 1))
    run_step "$n" "$total" "$step"
  done
  printf '✓ configs installed\n'
}

install_brew_packages() {
  install_missing --formula "${BREW_PACKAGES[@]}"
  install_missing --cask "${BREW_CASKS[@]}"

  # tflint left homebrew-core; upstream ships it as a cask in its own tap. Brew 7
  # refuses to load third-party taps until they are trusted.
  if ! command -v tflint &>/dev/null; then
    brew tap terraform-linters/tap
    brew trust --tap terraform-linters/tap
    brew install --cask tflint
  fi
}

clone_dependencies() {
  # Powerlevel10k theme, loaded by .zshrc.
  clone_if_missing "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k" \
    --depth=1 https://github.com/romkatv/powerlevel10k.git

  # lazy.nvim plugin manager; nvim installs the plugins themselves on first launch.
  clone_if_missing "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/lazy.nvim" \
    --filter=blob:none --branch=stable https://github.com/folke/lazy.nvim.git

  # oh-my-zsh custom plugins, enabled in .zshrc.
  local plugins="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"
  clone_if_missing "$plugins/zsh-autosuggestions" \
    --depth=1 https://github.com/zsh-users/zsh-autosuggestions.git
  clone_if_missing "$plugins/zsh-syntax-highlighting" \
    --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting.git
}

link_configs() {
  # gpg refuses a ~/.gnupg that is not 0700, and stow would create it as 0755.
  mkdir -p "$HOME/.gnupg" && chmod 700 "$HOME/.gnupg"
  remove_drifted_targets
  # --no-folding links files individually instead of linking whole directories,
  # so tools writing runtime state next to a config (logs, caches) don't write
  # into this repo.
  stow --no-folding --dir=packages --target="$HOME" --restow "${STOW_PACKAGES[@]}"
  merge_codex_config
  merge_pi_settings
  render_pi_mcp
}

merge_codex_config() {
  # Codex rewrites config.toml with project trust, plugin paths and other local state.
  uv run --no-project --with tomlkit==0.13.3 python - "$HOME/.codex" <<'PYTHON'
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile

import tomlkit


def merge(target, defaults):
    for key, value in defaults.items():
        if isinstance(value, tomlkit.items.Table) and key in target:
            merge(target[key], value)
        else:
            target[key] = value


directory = Path(sys.argv[1])
config = directory / "config.toml"
original = config.read_text() if config.exists() else ""
settings = tomlkit.parse(original)
merge(settings, tomlkit.parse((directory / "config.base.toml").read_text()))
updated = tomlkit.dumps(settings)
if updated != original:
    tomlkit.parse(updated)
    with NamedTemporaryFile("w", dir=directory, delete=False) as tmp:
        tmp.write(updated)
    Path(tmp.name).replace(config)
PYTHON
}

setup_codex() {
  if ! command -v codex &>/dev/null; then
    echo "Codex CLI missing. Run codex plugin marketplace upgrade after installing it."
    return 0
  fi
  CODEX_HOME="$HOME/.codex" codex plugin marketplace upgrade
  if command -v rex &>/dev/null; then
    CODEX_HOME="$HOME/.codex" rex skill setup --agent codex
  fi
}

merge_pi_settings() {
  local settings="$HOME/.pi/agent/settings.json" tmp
  local inputs=("$HOME/.pi/agent/settings.base.json")
  # The old Stow link may be dangling after pulling the renamed base file.
  if [ -e "$settings" ]; then
    inputs=("$settings" "${inputs[@]}")
  fi

  # Replace the link itself, never its target. Pi writes installation state here.
  tmp=$(mktemp "$settings.XXXXXX")
  if ! jq -es --argjson count "${#inputs[@]}" '
    if length == $count and all(.[]; type == "object") then add
    else error("Expected one JSON object per Pi settings file") end
    # Older templates listed these auto-discovered skills explicitly.
    | if (.skills | type) == "array" then
        .skills -= ["~/.claude/skills/cleanup-merged-branches", "~/.claude/skills/discovery",
                    "~/.agents/skills/cleanup-merged-branches", "~/.agents/skills/discovery"]
        | if .skills == [] then del(.skills) else . end
      else . end
  ' "${inputs[@]}" > "$tmp"; then
    rm -f "$tmp"
    return 1
  fi
  mv -f "$tmp" "$settings"
}

render_pi_mcp() {
  local agent_dir="$HOME/.pi/agent" tmp
  tmp=$(mktemp "$agent_dir/mcp.json.XXXXXX")
  # Pi expands OAuth clientSecret at runtime, but takes clientId literally.
  if ! jq -es '
    def missing_vars:
      [.. | strings | select(startswith("!") | not)
       | scan("\\$\\{[A-Za-z_][A-Za-z0-9_]*\\}") | .[2:-1]
       | select((env[.] // "") == "")] | unique;

    if length != 1 or (.[0].mcpServers | type) != "object" then
      error("Expected one Pi MCP config with an mcpServers object")
    else .[0] end
    | (.mcpServers | to_entries[] | select(.value.enabled != false)
      | .key as $server | (.value | missing_vars) as $missing
      | select($missing | length > 0)
      | if $server == "slack" then
          "Pi MCP slack (optional, skipped): missing \($missing | join(", "))\n"
        else
          "Pi MCP \($server): missing \($missing | join(", "))\n"
        end | stderr | empty),
    (if .mcpServers.slack == null or .mcpServers.slack.enabled == false then .
     elif (.mcpServers.slack | missing_vars | length) > 0 then del(.mcpServers.slack)
     else .mcpServers.slack.oauth.clientId = env.SLACK_MCP_CLIENT_ID end)
  ' "$agent_dir/mcp.base.json" > "$tmp"; then
    rm -f "$tmp"
    return 1
  fi
  mv -f "$tmp" "$agent_dir/mcp.json"
}

link_ghostty_config() {
  local dir="$HOME/Library/Application Support/com.mitchellh.ghostty"
  mkdir -p "$dir"
  ln -sf "$REPO_DIR/packages/ghostty/config" "$dir/config"
}

install_vscode_extensions() {
  command -v code &>/dev/null || return 0

  local installed ext
  installed=$(code --list-extensions)
  for ext in "${VSCODE_EXTENSIONS[@]}"; do
    grep -qix "$ext" <<<"$installed" || code --install-extension "$ext"
  done
}

# Hooks live in tracked .githooks/; git ignores them unless pointed there.
# Repo-local config (not committed), so this re-applies on every machine.
install_git_hooks() {
  git config core.hooksPath .githooks
}

# Stow aborts if a real file sits where it wants a symlink. Tools do this to us:
# aicodemetricsd rewrites ~/.claude/settings.json atomically, replacing the
# symlink with a plain file. Drift cleanup only checks paths matching a package
# source; Pi's generated files are handled separately. `-ef` (same inode)
# protects the repo file if the target resolves to it through an old symlink.
remove_drifted_targets() {
  local pkg src target
  for pkg in "${STOW_PACKAGES[@]}"; do
    while IFS= read -r -d '' src; do
      target="$HOME/${src#packages/$pkg/}"
      if { [ -e "$target" ] || [ -L "$target" ]; } && [ ! "$target" -ef "$src" ]; then
        echo "removed drifted $target"
        rm -f "$target"
      fi
    done < <(find "packages/$pkg" \( -type f -o -type l \) -print0)
  done
}

install_missing() {
  local kind=$1; shift
  local installed pkg
  installed=$(brew list "$kind")
  for pkg in "$@"; do
    grep -qx "$pkg" <<<"$installed" || brew install "$kind" "$pkg"
  done
}

clone_if_missing() {
  local dest=$1; shift
  [ -d "$dest" ] || git clone "$@" "$dest"
}

# Shows one live spinner line that each step overwrites, keeping output only
# when a step fails or has something to report.
run_step() {
  local n=$1 total=$2 step=$3
  local label="$n/$total ${step//_/ }" log pid status

  log=$(mktemp)

  # `set -e` is ignored inside functions called from conditions, so the step
  # runs in a subshell that re-enables it and we read its status explicitly.
  ( set -e; "$step" ) >"$log" 2>&1 &
  pid=$!
  spin "$pid" "$label"
  wait "$pid" && status=0 || status=$?

  if [ "$status" -ne 0 ]; then
    printf '✗ %s\n' "$label"
    sed 's/^/    /' "$log"
    rm -f "$log"
    exit "$status"
  fi

  [ -t 1 ] || printf '✓ %s\n' "$label"
  [ -s "$log" ] && sed 's/^/    /' "$log"
  rm -f "$log"
  return 0
}

spin() {
  local pid=$1 label=$2 i=0
  local frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)

  [ -t 1 ] || { wait_quietly "$pid"; return 0; }

  while kill -0 "$pid" 2>/dev/null; do
    printf '\r%s %s' "${frames[i++ % ${#frames[@]}]}" "$label"
    sleep 0.1
  done
  printf '\r\033[K'
}

# `wait` here would consume the status that run_step reads, so poll instead.
wait_quietly() {
  while kill -0 "$1" 2>/dev/null; do sleep 0.1; done
}

hide_cursor_while_running() {
  [ -t 1 ] || return 0
  printf '\033[?25l'
  # Ctrl-C must also stop the backgrounded step, or it outlives the script.
  trap 'printf "\033[?25h"; kill $(jobs -p) 2>/dev/null || true' EXIT
  trap 'exit 130' INT TERM
}

main
