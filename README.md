# Configs

Personal dotfiles for macOS (Apple Silicon), managed with
[GNU Stow](https://www.gnu.org/software/stow/). Each directory under
`packages/` holds the config for one tool and is symlinked into place.

## Usage

Run this after the [new machine setup](#new-machine-setup), and again whenever
packages or dependencies change:

```sh
./install.sh
```

It installs Homebrew dependencies, links the configs, and sets up editor and
agent plugins. It is safe to re-run.

> [!WARNING]
> This repo is the source of truth. `install.sh` deletes any existing file that
> sits where a tracked config should link. Back up configs you want to keep.

To link a single package:

```sh
stow --no-folding --dir=packages --target="$HOME" --restow <package>
```

**Pi:** Edit [settings.base.json](packages/pi/.pi/agent/settings.base.json) for
shared preferences and model bookmarks, and
[mcp.base.json](packages/pi/.pi/agent/mcp.base.json) for shared MCP servers.
Run `./install.sh` after changes; Stow alone only links the templates.
The installer merges shared settings into `~/.pi/agent/settings.json`, preserving
local-only keys, and regenerates `~/.pi/agent/mcp.json` from the MCP template.
Edits to the generated MCP config are overwritten on the next install.
See [Pi setup](docs/pi.md) for the Superpowers workflow, model selection,
local extensions and delegation checks.

## New machine setup

### 1. Install prerequisites

Install the Xcode Command Line Tools and [Homebrew](https://brew.sh/), then put
`brew` on your `PATH`:

```sh
xcode-select --install
eval "$(/opt/homebrew/bin/brew shellenv)"
```

Install [oh-my-zsh](https://ohmyz.sh/):

```sh
RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL \
  https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
```

Install the apps you use, such as Ghostty, VS Code, Claude Code and Codex CLI.
`install.sh` only configures them. For VS Code extensions, also run
"Shell Command: Install 'code' command in PATH" from its command palette.

### 2. Clone and install

```sh
git clone https://github.com/nicholascannon/configs.git ~/configs
cd ~/configs
./install.sh
```

### 3. Install Node and log in to GitHub

Open a new terminal so `.zshrc` loads, then:

```sh
fnm install --lts
fnm default lts-latest
gh auth login
```

Choose HTTPS and decline the offer to configure git; this repo already does.

### 4. Add machine-local config

Keep these settings and credentials outside the repo. The first install can
finish before you have any of the credentials below.

#### Git

Follow [Git identity and signing](docs/git-identity-and-signing.md) to set up
`~/.gitconfig`, GPG signing, and your public key on GitHub.

#### Shell environment

Add the following as `export NAME='value'` lines in `~/.zshrc.local`, replacing
`NAME` and `value` with the variable and its actual value. These are the variables
`./install.sh` checks for Pi’s MCP servers:

| Variable | Used by | Where to get it |
| --- | --- | --- |
| `CONTEXT7_API_KEY` | Context7 in Pi | Sign in at [context7.com](https://context7.com) and create an API key in the dashboard. |
| `SLACK_MCP_CLIENT_ID` | Pi Slack (optional) | In your [Slack app](#pi-slack), copy **Basic Information → App Credentials → Client ID**. |
| `SLACK_MCP_CLIENT_SECRET` | Pi Slack (optional) | In the same app, copy **Basic Information → App Credentials → Client Secret**. |

Open a new terminal after editing the file so `.zshrc` loads the exports. The
installer reports missing variables by name, never by value. Leave both Slack
variables unset on machines that don’t need Slack; the installer will skip it.

#### Pi startup model

The installer's settings merge preserves keys the template does not define, and
the template deliberately omits `defaultModel`/`defaultProvider`. Each machine
owns its startup model in `~/.pi/agent/settings.json`: open `/model`, pick the
model for that machine's provider, and press `Ctrl+S` to persist it for new
sessions. Subagents inherit the parent model; the parent picks
`provider/model:level` per dispatch from the scoped `enabledModels` list, so
the template carries no per-role model pins.

#### AWS

Set up `~/.aws/config` with your organization’s SSO settings, then run
`aws sso login`.

#### Pi Linear

Run `pi mcp login linear` and authorize the connection in your browser. There’s
no environment variable to set. On machines where you don’t use Linear, you can
ignore the sign-in notice.

#### Pi Slack

1. Create or reuse a workspace-approved
   [Slack app](https://docs.slack.dev/ai/slack-mcp-server/connect-to-harnesses/).
2. In the app settings, enable **Slack Model Context Protocol (MCP) Server** under
   **Agents**, not **MCP Servers**.
3. Under **OAuth & Permissions**, add the **User Token Scopes** you need (start
   with `search:read.public` for public channel search) and save
   `http://127.0.0.1:3118/callback` as a redirect URL.
4. Set both Slack variables from [Shell environment](#shell-environment). In a new
   terminal, rerun `./install.sh` so it adds Slack to Pi’s config, then sign in:

   ```sh
   pi mcp login slack
   pi mcp list
   ```

#### Codex CLI

Install the Codex CLI before running `./install.sh`. The installer merges
[config.base.toml](packages/codex/.codex/config.base.toml) into
`~/.codex/config.toml` and runs `codex plugin marketplace upgrade`. This
refreshes all configured Git marketplaces and installs Superpowers from
obra, AWS Core from AWS and Context7 from Upstash. If you installed the CLI
later, run the marketplace command once.

Run `codex login` and use `codex mcp login context7` to authorize Context7.
For AWS account access, follow [AWS setup](#aws). Check the result with
`codex plugin list` and `codex mcp list`. If Rex is on your PATH,
the installer adds its Codex skill and session hook. Review the hook with
`/hooks` on first use.

Codex shares Claude’s global instructions and reads the custom skills in
[`~/.agents/skills/`](packages/agents/.agents/skills/) directly. The template
sets Vim mode, the status line, concise replies, medium reasoning and Neovim.
Rerun `./install.sh` after editing it. Stow alone only links the template.
Your model, trust decisions and desktop settings stay local. Removing a key
from the template leaves its last value in the live config.

#### Claude Code

Register the Context7 MCP server using the key from
[Shell environment](#shell-environment):

```sh
claude mcp add --transport http --scope user context7 \
  https://mcp.context7.com/mcp --header "CONTEXT7_API_KEY: <key>"
```

## Troubleshooting

- **Pi's `aws-mcp` fails with `Invalid request parameters`:** the AWS session
  has expired. Run `aws sso login`.

See [AGENTS.md](AGENTS.md) for the package list, architecture and design notes.
