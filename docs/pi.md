# Pi setup

Start with a model that can coordinate the work. You don't have to pick the
most capable model just because one part of a feature might be difficult.
The parent can choose a different model and thinking level for each task.

## Daily workflow

1. Start `pi` in the repo. Use `/model` to pick a model available on this
   machine and `/thinking` to adjust effort. Medium is the starting point.
2. Describe the outcome and constraints. For a feature, work through the
   design with Superpowers, then review its implementation plan.
3. Choose **native** execution for a small, tightly coupled change. The parent
   implements the plan and gets a final independent review. Choose
   **subagent-driven** execution when each task merits its own fresh worker
   and review before the next task starts.

For example, “Get a subagent to run the focused tests and report failures”
asks for execution, not diagnosis. If a failure needs investigation, the
parent can give that follow-up to a stronger model. Low effort never relaxes
permissions or safety checks.

## Who decides what?

```text
Pi parent session
  ├── Superpowers skills       → workflow, task boundaries and review gates
  ├── Global + repo AGENTS.md → coding conventions and delegation policy
  ├── delegation-models.ts    → available models for this session
  └── pi-subagents            → launches and tracks the selected agents
```

The parent handles quick questions and trivial edits directly. It can send
independent investigations to parallel scouts, a prescribed command to a
`delegate`, or a substantial implementation to a `worker`. The full decision
tables live in [Pi's global instructions](../packages/pi/.pi/agent/AGENTS.md#pi-delegation-parent-session-only).

The parent specifies `provider/model:level` at dispatch. If it omits the
model, native children normally inherit the parent model. If it omits effort,
[our settings](../packages/pi/.pi/agent/settings.base.json) set `worker` and
`delegate` to medium. We leave `scout` at the built-in low and `reviewer` and
`oracle` at high. These are fallbacks, not limits. Pi adjusts unsupported
levels to the model's capabilities; for example, its GLM 5.3 Flash catalogue
entry maps a medium request to high.

## How model discovery works

[delegation-models.ts](../packages/pi/.pi/agent/extensions/delegation-models.ts)
adds a `<delegation_models>` section to the parent's system prompt before each
run. It lists only models that meet all three conditions:

- In Pi's current session scope (`enabledModels`, `--models` or `/scoped-models`).
- Reported available by Pi's model registry.
- On the same provider as the active parent model.

This lets the work and personal machines share one configuration without
sending the parent to the shell to discover models. Switching providers or
narrowing the session scope changes the list on the next prompt.

With no scope, Pi treats the whole catalogue as eligible. Rather than inject
that entire list, the extension omits the section. It does the same if there
are no matches or the `subagent` tool isn't active. Without a list, the
instructions tell the parent to use its own model.

The extension supplies names, not capability rankings. It doesn't enforce a
model allowlist, check quota or route requests. The parent still makes the
choice. See [pi-subagents model settings](https://github.com/nicobailon/pi-subagents/blob/main/docs/models.md)
for overrides and enforcement.

### Why inject the list?

We tried the same small TypeScript feature in disposable checkouts with an
Astra parent at medium effort. The feature added an optional separator to an
ID formatter. These are observed child sessions, not permanent assignments:

| Stage | No discovery | Shell discovery | Prompt extension |
| --- | --- | --- | --- |
| Implementation | Astra low | Luna low | Luna low |
| Task review | Astra medium | Sol medium | Sol medium |
| Final review | Astra high | Astra high | Astra high |

The extension reproduced the shell-based choices without a discovery call.
In a separate command test, excluding Luna from the session scope led the
parent to choose Sol low. These runs verified Codex behavior, not live
OpenRouter routing or a general performance improvement.

## What else is installed?

| Package | Purpose |
| --- | --- |
| [Superpowers](https://github.com/obra/superpowers) | Design, planning, debugging, implementation and review skills |
| [pi-subagents](https://github.com/nicobailon/pi-subagents) | Agent roles, parallel runs and background work |
| `pi-lens` | Code navigation, structural search and diagnostics |
| `pi-tasklist` | Task tracking during a session |
| `@juicesharp/rpiv-ask-user-question` | Interactive questions and choices |
| `pi-web-access` | Web search and content retrieval |
| `pi-vim` | Vim-style input controls |

Pi also discovers [local extensions](../packages/pi/.pi/agent/extensions/)
from the Stow package. Alongside model discovery, `rex-session-naming.ts`
provides Rex session context and `statusline.ts` shows context usage, model,
effort, directory, branch and session cost.

## Maintenance and verification

- **Models and defaults:** Edit `enabledModels` or `subagents` in
  [settings.base.json](../packages/pi/.pi/agent/settings.base.json). Run
  `./install.sh` from the repo root, then start a fresh session. Stow alone
  doesn't merge the template into the live settings.
- **Instructions:** Pi's `AGENTS.md` is a separate superset of
  [CLAUDE.md](../packages/claude/.claude/CLAUDE.md). Update shared rules in
  both files and keep Pi delegation rules in Pi only. Use `/reload` after
  changing linked instructions or extensions.
- **Access:** Use `/login` for model providers. See
  [machine-local setup](../README.md#4-add-machine-local-config) for MCP
  credentials. Keep credentials out of tracked files.
- **Unexpected model:** Check `/scoped-models` and `/subagents-models worker`.
  The latter shows role defaults, not necessarily what the parent requested.
  Inspect the dispatch's `model` field and the child session's `model_change`
  and `thinking_level_change` events to compare requested and actual settings.
- **Smoke test:** In this repo, ask “Get a subagent to run `git status --short`
  and report the result.” Check for a `delegate` at low effort without a
  preceding `pi --list-models` call. Narrow the scope, repeat in a fresh
  session and check that the excluded model isn't selected.
