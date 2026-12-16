# Pi settings implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Keep Pi runtime state private while syncing shared preferences.

**Architecture:** Stow the base, not the writable settings. Apply shared keys to a local file on every install.

**Tech Stack:** Bash, GNU Stow, jq (already installed by `install.sh`).

**Spec:** [Machine-local Pi settings](../specs/2026-12-16-pi-settings-design.md)

## Global constraints

Preserve the current device ID and changelog state outside Git. Never modify `auth.json`. Leave other Stow targets unchanged.

## Review focus

- Fresh home: local file equals the shared base.
- Live old link: preserve local values without modifying the target.
- Broken old link after pull: replace it with a file.
- Repeat installation: shared keys win; local keys survive without duplicating bookmarks.
- Invalid input: fail without replacing existing settings.

### Task 1: Migrate Pi settings

**Files:** `packages/pi/.pi/agent/settings.json` → `settings.base.json` in the same directory, `install.sh`, `README.md`, `AGENTS.md`.

- [x] Test `link_configs` with only the Pi package in a temporary home. Check `test -f "$settings" && test ! -L "$settings"` after install. Expect the symlink check to fail before migration.
- [x] Preserve the live settings as a private regular file before removing the old source. Omit runtime fields from the base. Keep the OpenRouter defaults and append Astra, Sol and Luna in that order.
- [x] Add a merge step to `install.sh` using jq and a same-directory temporary file, with atomic replacement only on success. Update the shared settings path and reinstallation instructions in both docs.
- [x] Check all five cases above in isolation, run `bash -n install.sh`, and verify Pi’s model list and the live file without displaying IDs. Verify no runtime fields in the base or added diff lines.
- [x] Review the scoped diff for `fix(pi): keep writable settings outside the dotfiles repo`.
