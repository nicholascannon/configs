# Shared Pi MCP configuration

Use one tracked configuration for Pi on both Macs. Add Linear and Slack alongside Context7, GitHub, and AWS. Do not add machine profiles or publish work app credentials or identifiers.

## Approaches

- Keep the existing Stow symlink and put Slack’s literal app client ID in the public config. Pi can resolve the client secret from the environment but cannot resolve `oauth.clientId` there. This is simpler but publishes a work app identifier.
- Generate the live config at install time from one tracked template. This lets both Slack values come from the environment and keeps Slack off the personal machine when unconfigured. Chosen.

## Behavior

Stow links `~/.pi/agent/mcp.base.json`; `./install.sh` atomically replaces `~/.pi/agent/mcp.json` with a generated file. The template stays authoritative: edit it rather than the generated file. Of the Slack values, write only the client ID; leave the client secret as a runtime placeholder. Other servers’ runtime configuration stays unchanged.

Install reports missing or empty exported variables by name without printing their values or failing. If neither Slack variable is present, report Slack as optional and omit it; if one is present, report which one is missing and omit Slack. Once both are set, rerun the installer and sign in via Pi. Linear is always configured and uses native OAuth; Pi may show a sign-in notice on personal machines.

Slack uses the official hosted endpoint and requires a workspace-approved Slack app. Credentials and tokens stay out of Git. The installer neither connects to MCP servers nor initiates OAuth.
