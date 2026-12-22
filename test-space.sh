#!/bin/sh
set -eu
cd "$(dirname "$0")"

test_tmux() { tmux -L "test-space-$$" "$@"; }
space() { sed -n '/^bind Space {$/,/^}$/p' tmux.conf | sed '1d;$d' | test_tmux source-file -; }

test_tmux -f /dev/null new-session -d -x 161 -y 47 'sleep 30'
trap 'test_tmux kill-server' EXIT
test_tmux set -g default-command 'sleep 30'
test_tmux source-file -n tmux.conf

space
space
space
test_tmux select-pane -L
space
space
test "$(test_tmux list-panes -F '#{pane_left}:#{pane_height}' | sort | paste -sd ' ' -)" = '0:15 0:15 0:15 81:15 81:15 81:15'
space
test "$(test_tmux display-message -p '#{pane_width}')" -lt 80
