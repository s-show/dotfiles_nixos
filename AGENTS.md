# Repository Guidelines

## Project Structure & Module Organization
This repository is a Nix Flakes-based dotfiles setup for NixOS on WSL. Core entry points are `flake.nix`, `configuration.nix`, and `home.nix`. Machine targets are defined in `flake.nix` as `desktop` (`x86_64-linux`) and `zenbook` (`aarch64-linux`).

System-level secrets are managed with `sops-nix` via `secrets/secrets.yaml`; the age key pair must stay outside the repo at `~/.config/sops/age/keys.txt`.

Most user-facing configuration lives under `home/`:
- `home/nvim`, `home/nvim_ime`, `home/nvim_demo`, `home/nvim_minimum`: Neovim variants (main, Japanese IME optimized, demo, minimal)
- `home/zsh`, `home/tmux`, `home/superfile`: shell and terminal tooling
  - `home/zsh/zeno/`: zeno snippets and completions written in TypeScript
  - `home/tmux/tmux-which-key/`: custom tmux-which-key config and init script
- `home/scripts`: helper scripts used by Home Manager symlinks (AI tool wrappers, tmux pane resizers, etc.)
- `home/packages`: local Nix package definitions (`wsl-notify-send.nix`)
- `home/opencode/`: OpenCode plugins (`notification.js`, `env-protection.js`)

Additional modules imported by `home.nix`:
- `home/zsh/zsh.nix`
- `home/fzf.nix`
- `home/git.nix`
- `home/direnv.nix`
- `home/opencode/opencode.nix`

## Build, Test, and Development Commands
- `nix flake check`: validate flake evaluation and module wiring
- `nix flake show`: inspect available outputs and machine names
- `nix flake update`: refresh flake inputs and update `flake.lock`
- `./home/scripts/flakes-update.sh`: run the full system rebuild workflow
- `nvim -u home/nvim/init.lua`: test the main Neovim config in isolation
- `nvim -u home/nvim_ime/init.lua`: test the IME Neovim config in isolation

Use the smallest command that proves the change. For example, a Zsh edit usually needs `nix flake check`, while a Neovim plugin change should also be smoke-tested with `nvim -u ...`.

## Coding Style & Naming Conventions
Use 2-space indentation in Nix files and preserve the existing Lua style in `home/nvim/**`. Keep module names descriptive and file names lowercase with hyphens or underscores, matching existing patterns such as `wsl-notify-send.nix` and `statusline-command.sh`.

Prefer small, focused modules over large mixed-purpose files. Use `nixfmt-rfc-style` for Nix formatting when needed. Do not commit generated secret material or machine-local paths.

## Testing Guidelines
There is no dedicated unit test suite. Validation is command-driven:
- run `nix flake check` for all config changes
- run the affected script directly when editing `home/scripts/*`
- open the relevant Neovim profile when editing `home/nvim*`

Document any manual verification in the PR when behavior cannot be checked automatically.

## Commit & Pull Request Guidelines
Recent history uses short, imperative commit messages, often in Japanese, for example `tmux の操作性アップのための設定を追加`. Keep commits scoped to one change.

PRs should include a short summary, affected machine targets if relevant, validation commands run, and screenshots only when changing visible terminal UI behavior. Never include `keys.txt` or decrypted secrets; the pre-commit hook blocks `keys.txt` by name.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

When the user types `/graphify`, use the installed graphify skill or instructions before doing anything else.

Rules:
- For codebase questions, first run `graphify query "<question>"` when graphify-out/graph.json exists. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- Dirty graphify-out/ files are expected after hooks or incremental updates; dirty graph files are not a reason to skip graphify. Only skip graphify if the task is about stale or incorrect graph output, or the user explicitly says not to use it.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
