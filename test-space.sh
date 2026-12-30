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

test_tmux new-window
test_tmux split-window -v
space
test "$(test_tmux list-panes -F '#{pane_left}:#{pane_height}' | sort | paste -sd ' ' -)" = '0:23 0:23 81:47'

# A single shell regains its top row after a reload.
test_tmux new-window
test_tmux set -w pane-border-status top
sed -n '/^# Pane borders/,/^# Status bar/p' tmux.conf | test_tmux source-file -
test "$(test_tmux display-message -p '#{pane-border-status} #{pane_top}')" = 'off 0'

# Close the lower left pane. Keep the column widths and balance the right stack.
test_tmux split-window -h -l 60
test_tmux split-window -v -l 10
test_tmux select-pane -L
test_tmux split-window -v -l 10
test_tmux set-hook -g after-select-layout 'wait-for -S balanced'
test_tmux kill-pane
test_tmux wait-for balanced
test "$(test_tmux list-panes -F '#{pane_width}:#{pane_height}' | sort | paste -sd ' ' -)" = '100:46 60:22 60:23'
test_tmux display-message -p '#{E:pane-border-format}' | grep -q ' ACTIVE '
test_tmux kill-pane -a
test "$(test_tmux display-message -p '#{pane-border-status} #{pane_top}#{E:pane-border-format}')" = 'off 0'

# Run a process named hcom and supply agent records without starting an agent.
fixture=$(mktemp -d)
trap 'test_tmux kill-server; rm -r "$fixture"' EXIT
mkdir "$fixture/bin"
cp "$(command -v jq)" "$fixture/hcom"
printf '#!/bin/sh\ncat "$0.json"\n' > "$fixture/bin/hcom"
chmod +x "$fixture/bin/hcom"
test_tmux set-environment -g PATH "$fixture/bin:$PATH"
pane=$(test_tmux new-window -P -F '#{pane_id}' "$fixture/hcom" -Rr .)
server=$(test_tmux display-message -p '#{pid}')
agent_border() {
    printf '[{"name":"%s","launch_context":{"pane_id":"%s","env":{"TMUX":"test,%s,0"}}}]\n' "$1" "$pane" "$2" > "$fixture/bin/hcom.json"
    test_tmux set-hook -R @agent_border
    test_tmux display-message -p '#{pane-border-status} #{pane_top}'
}
test "$(agent_border milo 0)" = 'off 0'
test "$(agent_border milo "$server")" = 'top 1'
test "$(agent_border '' "$server")" = 'off 0'
