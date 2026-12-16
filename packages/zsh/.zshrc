# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:/usr/local/bin:$PATH

# Path to your oh-my-zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time oh-my-zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="powerlevel10k/powerlevel10k"

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in $ZSH/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment one of the following lines to change the auto-update behavior
# zstyle ':omz:update' mode disabled  # disable automatic updates
# zstyle ':omz:update' mode auto      # update automatically without asking
# zstyle ':omz:update' mode reminder  # just remind me to update when it's time

# Uncomment the following line to change how often to auto-update (in days).
# zstyle ':omz:update' frequency 13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS="true"

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# You can also set it to another string to have that shown instead of the default red dots.
# e.g. COMPLETION_WAITING_DOTS="%F{yellow}waiting...%f"
# Caution: this setting can cause issues with multiline prompts in zsh < 5.7.1 (see #5765)
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(git docker aws vi-mode terraform zsh-autosuggestions zsh-syntax-highlighting)

source $ZSH/oh-my-zsh.sh

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
if [[ -n $SSH_CONNECTION ]]; then
  export EDITOR='vim'
else
  export EDITOR='nvim'
fi

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# History: shared across all open shells, deduplicated, kept for years.
# Write each command to the history file immediately and import other shells'
# new commands into this one, so every tab/window sees what the others ran.
setopt SHARE_HISTORY
# Record a timestamp and duration with each entry.
setopt EXTENDED_HISTORY
# Drop earlier copies of a command when it is run again.
setopt HIST_IGNORE_ALL_DUPS
# Don't record commands that start with a space (for secrets).
setopt HIST_IGNORE_SPACE
# Collapse runs of whitespace so near-duplicates dedupe.
setopt HIST_REDUCE_BLANKS
# Entries kept in memory per shell.
HISTSIZE=100000
# Entries kept in the history file.
SAVEHIST=100000

bindkey -v # make vi-mode plugin work properly
KEYTIMEOUT=1 # 10ms instead of 400ms wait after Esc

# The default (ANSI 8) is bright in the Brogrammer theme; 244 is a dim grey.
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=244'
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
bindkey -M viins '^ ' autosuggest-accept

source <(fzf --zsh)
export FZF_DEFAULT_COMMAND='rg --files --hidden --glob "!.git"'
export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND
export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"

eval "$(zoxide init zsh)"

# tfswitch installs terraform binaries in ~/bin; ~/.local/bin holds uv/pipx/claude executables
export PATH="$HOME/.local/bin:$PATH:$HOME/bin"

eval "$(fnm env --use-on-cd --log-level quiet)"

# Aliases
alias c="clear"
alias n="nvim"
alias nf="n \$(fzf)"

# Claude aliases
alias sonnet="claude --model sonnet"
alias opus="claude --model opus"
alias ask="claude --tools \"\" -p --model haiku"

# Pi aliases
alias astra="pi --model openai-codex/gpt-6.3-astra"
alias sol="pi --model openai-codex/gpt-6.2-sol"

# Git aliases
alias gaa="git add ."
alias gs="git status"
alias gb="git branch"
alias gc="git checkout"
alias gcm="git checkout main"
alias gpum="git pull upstream main"
alias gl="git log --all --graph --decorate --oneline"

# Open new Ghostty window in current directory
gw() {
  local dir="$(pwd)"
  if ps -ax -o comm= | grep -qx '/Applications/Ghostty.app/Contents/MacOS/ghostty'; then
    osascript <<EOF
tell application "Ghostty"
    set cfg to new surface configuration
    set initial working directory of cfg to "$dir"
    new window with configuration cfg
    activate
end tell
EOF
  else
    open -a Ghostty.app --args --working-directory="$dir"
  fi
}

# Export every var in a .env-style file into the current shell
dotenv() { set -a; source "$1"; set +a; }

stop-all-docker() {
  docker stop $(docker ps -q) && docker rm $(docker ps -aq)
}

# --- AWS profile switching ---
AWS_PROFILE_FILE="$HOME/.aws/current_profile"

# On shell startup, load the persisted profile (if any)
if [[ -f "$AWS_PROFILE_FILE" ]]; then
  export AWS_PROFILE="$(< "$AWS_PROFILE_FILE")"
fi

# Wrapper: login + persist + export in one command
awsp() {
  local profile="${1}"
  if [[ -z "$profile" ]]; then
    echo "Usage: awsp <profile-name>"
    echo "Available profiles:"
    aws configure list-profiles
    return 1
  fi
  # Persist for new terminals
  echo "$profile" > "$AWS_PROFILE_FILE"
  # Set for the current shell
  export AWS_PROFILE="$profile"
  echo "AWS_PROFILE set to: $profile"
}

# Login + switch in one step
awsl() {
  local profile="${1}"
  if [[ -z "$profile" ]]; then
    echo "Usage: awsl <profile-name>"
    return 1
  fi
  aws sso login --profile "$profile" && awsp "$profile"
}

# Clear the active profile
awsc() {
  rm -f "$AWS_PROFILE_FILE"
  unset AWS_PROFILE
  echo "AWS_PROFILE cleared"
}

# sync AWS profile before every command to ensure we apply the correct profile
_aws_profile_sync() {
  if [[ -f "$AWS_PROFILE_FILE" ]]; then
    export AWS_PROFILE="$(< "$AWS_PROFILE_FILE")"
  else
    unset AWS_PROFILE
  fi
}
precmd_functions+=(_aws_profile_sync)

# Foundry (ETH cli)
export PATH="$PATH:$HOME/.foundry/bin"
export ETH_RPC_URL=https://ethereum-rpc.publicnode.com

# BTC utils
btc-get-tx() {
  curl -s "https://blockstream.info/api/tx/$1" | jq
}

# load local machine config
[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local
