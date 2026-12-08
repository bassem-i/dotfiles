#!/bin/zsh

# Refreshes the cached open-PR count (authored by you) into the tmux global
# option @my_pr_count every 5 minutes, so the session switcher can show it
# without making a network call on every popup open. Started once at tmux
# server start / config reload (guarded by pgrep in tmux.conf).

MAIN_REPO="${GIT_MAIN_REPO:-$HOME/repos/main}"
PIDFILE="/tmp/tmux-pr-count-daemon.pid"

echo $$ >"$PIDFILE"

while true; do
  count="$(cd "$MAIN_REPO" 2>/dev/null && gh pr list --author '@me' --state open --json number --jq 'length' 2>/dev/null)"
  [ -z "$count" ] && count="?"
  tmux set-option -g @my_pr_count "$count" 2>/dev/null
  sleep 300
done
