# Dotfiles

SwayFX, Kitty, Foot, Neovim, Vim, lf, Fuzzel, Zsh and Codex.

Install the software listed in `packages.txt` separately. Run `sh install.sh`
from this checkout to link the dotfiles and helpers. Existing regular files
and directories are moved to timestamped backups next to the links.

Add `~/.local/bin` to `PATH` and source `~/.config/shy-code/shy.zsh` from
`~/.zshrc`. Both `ai` and Neovim's `Ctrl+T` start Codex. Credentials and
machine-specific Codex profiles stay local.
