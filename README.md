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
shared preferences and model bookmarks. Run `./install.sh` after changes;
Stow alone only links the base. The installer replaces matching top-level keys
in `~/.pi/agent/settings.json` and keeps local-only keys such as the installation
ID and changelog versions. Changes made in Pi to shared keys last until the
next install.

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

Install the apps you use, such as Ghostty, VS Code and Claude Code.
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

These stay out of the repo because they hold secrets or per-machine settings:

- **Git:** see [Git identity and signing](#git-identity-and-signing).
- **Shell:** put secrets and work-specific aliases in `~/.zshrc.local`. Pi and
  omp need `export CONTEXT7_API_KEY=<key>` there.
- **AWS:** create `~/.aws/config`, then run `aws sso login`.
- **Claude Code:** register the Context7 MCP server:

  ```sh
  claude mcp add --transport http --scope user context7 \
    https://mcp.context7.com/mcp --header "CONTEXT7_API_KEY: <key>"
  ```

Get a Context7 key at [context7.com](https://context7.com).

## Git identity and signing

Identity and signing live in `~/.gitconfig`, outside this public repo.

1. Create a GPG key, or import an existing one with `gpg --import <file>`:

   ```sh
   gpg --quick-generate-key "Your Name <you@example.com>" ed25519 sign 2y
   ```

2. Find the key ID, which is the part after `ed25519/`:

   ```sh
   gpg --list-secret-keys --keyid-format=long
   ```

3. Configure git. Do not use `--global`: it writes to the tracked config in this
   repo if `~/.gitconfig` does not exist.

   ```sh
   git config --file ~/.gitconfig user.name "Your Name"
   git config --file ~/.gitconfig user.email "you@example.com"
   git config --file ~/.gitconfig user.signingkey <key-id>
   git config --file ~/.gitconfig commit.gpgsign true
   ```

4. Add the public key to [GitHub](https://github.com/settings/keys). Its email
   must be verified on your account.

   ```sh
   gpg --armor --export <key-id>
   ```

5. Restart the GPG agent and check that signing works:

   ```sh
   gpgconf --kill gpg-agent
   echo test | gpg --clearsign
   ```

## Troubleshooting

- **Pi's `aws-mcp` fails with `Invalid request parameters`:** the AWS session
  has expired. Run `aws sso login`.

See [AGENTS.md](AGENTS.md) for the package list, architecture and design notes.
