#!/bin/zsh

# Emits one line per tmux session as: "<session-name>\t<section>"
# sorted by section rank (backlog, in-progress, in-review). Sessions with no
# @section set (or an unrecognized one) default to backlog. The "HOME"
# session is always pinned above every section (empty section = unheadered).
#
# Name comes before section in the output (and this script's own name/section
# read below) because section can be empty for the pinned "HOME" row, and a
# leading empty field is silently swallowed by `read` when IFS is a tab
# (tab counts as IFS whitespace, so leading/trailing empty fields get
# trimmed) - putting the never-empty name field first avoids that trap.

tmux list-sessions -F $'#{session_name}\t#{@section}' 2>/dev/null |
  while IFS=$'\t' read -r name section; do
    if [ "$name" = "HOME" ]; then
      rank=0
      section=""
    else
      case "$section" in
      in-progress) rank=2 ;;
      in-review) rank=3 ;;
      *)
        rank=1
        section="backlog"
        ;;
      esac
    fi
    printf '%s\t%s\t%s\n' "$rank" "$name" "$section"
  done | sort -t $'\t' -k1,1n -k2,2 | cut -f2-
