#!/bin/sh
set -eu

here=$(cd "$(dirname "$0")" && pwd)
cfg=${XDG_CONFIG_HOME:-$HOME/.config}
stamp=$(date +%Y%m%d-%H%M%S)

link() {
    mkdir -p "$(dirname "$2")"
    if [ -e "$2" ] && [ ! -L "$2" ]; then
        mv "$2" "$2.before-shy-code.$stamp"
    fi
    ln -sfn "$1" "$2"
}

for name in sway kitty foot nvim lf fuzzel; do
    link "$here/$name" "$cfg/$name"
done
for helper in "$here"/bin/*; do
    link "$helper" "$HOME/.local/bin/${helper##*/}"
done

link "$here/vim/vimrc" "$HOME/.vimrc"
for file in syntax/shyc.vim syntax/shyasm.vim ftdetect/shyc.vim; do
    link "$here/nvim/$file" "$HOME/.vim/$file"
done
link "$here/environment.d/90-shycode.conf" "$cfg/environment.d/90-shycode.conf"
link "$here/shell/shy.zsh" "$cfg/shy-code/shy.zsh"
link "$here/AGENTS.md" "$HOME/.codex/AGENTS.md"
for config in "$here"/codex/*.toml; do
    [ -f "$config" ] || continue
    link "$config" "$HOME/.codex/${config##*/}"
done
