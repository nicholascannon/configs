# Machine-local Pi settings

Keep Pi preferences and model bookmarks shared across machines without publishing an installation ID or syncing changelog state. Keep authentication and all other Pi files as they are.

## Approaches

Stowing the live settings file makes Pi writes change the public checkout. A one-time copy avoids drift but misses future preference changes. Use the agreed merge instead: stow `settings.base.json` and let `install.sh` apply its top-level keys to a real `~/.pi/agent/settings.json`. Local-only keys survive. Run the installer after changing shared settings.

Preserve readable settings when replacing the old link, including this machine’s uncommitted state. A fresh install or a dangling old link starts from the base. Validate before replacing the destination, and never write through a symlink.
