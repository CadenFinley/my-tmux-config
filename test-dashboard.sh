#!/bin/sh
set -eu
cd "$(dirname "$0")"

unset TMUX TMUX_PANE
test_dir=$(mktemp -d)
export HOME="$test_dir" SHELL=/bin/sh HCOM_DIR="$test_dir/.hcom"
test_tmux() { tmux -S "$test_dir/test.sock" "$@"; }
trap 'test_tmux kill-server 2>/dev/null || true; rm -r "$test_dir"' EXIT
mkdir -p "$test_dir/.local/bin"
ln -s /bin/cat "$test_dir/.local/bin/hcom"

test_tmux -f /dev/null new-session -d -s main -n work 'exec cat'
test_tmux new-window -d -t main:1 -n dashboard 'exec cat # news.py dashboard'
for pass in 1 2; do
    sed -n '/^# Direct tmux commands/,/^}$/p; /^set-hook -g client-attached\[101\]/,/^}$/p' tmux.conf | test_tmux source-file -
done
test "$(test_tmux show-environment -g PATH)" = "PATH=$PATH:$HOME/.local/bin"

restore() { test_tmux set-hook -R -t main:0 client-attached; }
panes() { test_tmux list-panes -t main:1 -F '#{pane_id}'; }
news=$(panes)
restore
first=$(panes)
test "$(test_tmux display-message -p -t main:1 '#{window_panes}')" = 2
test "$(test_tmux display-message -p -t main:1 '#{window_zoomed_flag}')" = 0
restore
test "$(panes)" = "$first"
test_tmux kill-pane -t "$(panes | tail -1)"
test "$(panes)" = "$news"
test_tmux split-window -h -t main:1 'exec cat'
test_tmux resize-pane -Z -t main:1
zoomed=$(test_tmux display-message -p -t main:1 '#{pane_id}')
restore
test "$(test_tmux display-message -p -t main:1 '#{window_panes} #{window_zoomed_flag} #{pane_id}')" = "3 1 $zoomed"
test "$(test_tmux display-message -p -t main: '#{window_name}')" = work
