#!/bin/zsh

# Grouped session switcher (no fzf, no external deps): arrow keys / j,k move
# the cursor, Enter switches to the highlighted session, m then b/p/r move
# the highlighted session into backlog / in-progress / in-review without
# leaving the list, c creates a new worktree/session, and d deletes the
# highlighted session's worktree (with confirm).

SCRIPT_DIR="${0:A:h}"
LIST_CMD="$SCRIPT_DIR/list-sessions-by-section.sh"
MAIN_REPO="${GIT_MAIN_REPO:-$HOME/repos/main}"
current_session="$(tmux display-message -p '#S')"

load_sessions() {
  typeset -ga sec_arr name_arr
  sec_arr=()
  name_arr=()
  while IFS=$'\t' read -r name section; do
    [ -z "$name" ] && continue
    sec_arr+=("$section")
    name_arr+=("$name")
  done < <("$LIST_CMD")

  worktree_count="$(git -C "$MAIN_REPO" worktree list 2>/dev/null | tail -n +2 | wc -l | tr -d ' ')"

  local my_email
  my_email="$(git -C "$MAIN_REPO" config user.email 2>/dev/null)"
  if [ -n "$my_email" ]; then
    branch_count="$(git -C "$MAIN_REPO" for-each-ref refs/remotes/origin --format='%(authoremail)' 2>/dev/null | grep -Fc "<$my_email>")"
  else
    branch_count="?"
  fi

  pr_count="$(tmux show-options -gv @my_pr_count 2>/dev/null)"
  [ -z "$pr_count" ] && pr_count="…"
}

find_index() {
  local target="$1"
  for ((i = 1; i <= ${#name_arr[@]}; i++)); do
    [[ "${name_arr[$i]}" == "$target" ]] && { echo "$i"; return; }
  done
  echo 1
}

cursor_up() {
  if ((cursor > 1)); then
    ((cursor--))
  else
    cursor=${#name_arr[@]}
  fi
}

cursor_down() {
  if ((cursor < ${#name_arr[@]})); then
    ((cursor++))
  else
    cursor=1
  fi
}

section_color() {
  case "$1" in
  in-progress) echo $'\e[1;36m' ;;
  in-review) echo $'\e[1;35m' ;;
  *) echo $'\e[1;33m' ;;
  esac
}

draw() {
  clear
  local cols="${COLUMNS:-$(tput cols 2>/dev/null || echo 80)}"
  if [[ "$mode" == "move" ]]; then
    printf "\e[2mb backlog   p in-progress   r in-review   esc/q cancel\e[0m\n"
  else
    printf "\e[2mup/down or j/k move   enter switch   m move   c create   d delete   q quit\e[0m\n"
  fi
  printf "%s\n" "$(printf -- '─%.0s' {1..$cols})"
  printf "\e[2m%s worktrees   %s branches   %s open PRs\e[0m\n" \
    "$worktree_count" "$branch_count" "$pr_count"
  local last_section=""
  for ((i = 1; i <= ${#name_arr[@]}; i++)); do
    if [[ "${sec_arr[$i]}" != "$last_section" && -n "${sec_arr[$i]}" ]]; then
      local color="$(section_color "${sec_arr[$i]}")"
      local title="${(U)sec_arr[$i]}"
      printf "%s%s\e[0m\n" "$color" "$title"
    fi
    last_section="${sec_arr[$i]}"
    local marker="  "
    ((i == cursor)) && marker="> "
    local text="${name_arr[$i]}"
    [[ "$text" == "$current_session" ]] && text="$text (current)"
    if ((i == cursor)); then
      printf "\e[7m%s%s\e[0m\n" "$marker" "$text"
    else
      printf "%s%s\n" "$marker" "$text"
    fi
  done
}

load_sessions
cursor="$(find_index "$current_session")"
mode="normal"

while true; do
  draw
  IFS= read -rsk1 key

  if [[ "$mode" == "move" ]]; then
    mode="normal"
    case "$key" in
    b | p | r)
      moved_name="${name_arr[$cursor]}"
      if [ "$moved_name" != "HOME" ]; then
        case "$key" in
        b) tmux set-option -t "$moved_name" @section backlog ;;
        p) tmux set-option -t "$moved_name" @section in-progress ;;
        r) tmux set-option -t "$moved_name" @section in-review ;;
        esac
        load_sessions
        cursor="$(find_index "$moved_name")"
      fi
      ;;
    esac
    ((cursor < 1)) && cursor=1
    ((cursor > ${#name_arr[@]})) && cursor=${#name_arr[@]}
    continue
  fi

  case "$key" in
  $'\e')
    key2=""
    read -rsk1 -t 0.01 key2
    if [[ "$key2" == "[" ]]; then
      key3=""
      read -rsk1 -t 0.01 key3
      case "$key3" in
      A) cursor_up ;;
      B) cursor_down ;;
      esac
    else
      exit 0
    fi
    ;;
  k) cursor_up ;;
  j) cursor_down ;;
  m) mode="move" ;;
  c)
    printf "\nNew branch name: "
    read -r branch_name
    if [ -n "$branch_name" ]; then
      tmux run-shell -b "'$SCRIPT_DIR/git-checkout-worktree.sh' '$branch_name'"
      exit 0
    fi
    ;;
  d)
    target="${name_arr[$cursor]}"
    if [ "$target" = "HOME" ]; then
      printf "\n'HOME' is pinned and can't be deleted from here."
      read -rsk1 -t 2 _
    else
      printf "\nDelete worktree/session '%s'? This trashes the worktree, deletes the branch, and kills the session. [y/N] " "$target"
      read -rsk1 confirm
      if [[ "$confirm" == [yY] ]]; then
        tmux run-shell -b "'$SCRIPT_DIR/git-delete-worktree.sh' '$target'"
        exit 0
      fi
    fi
    ;;
  q) exit 0 ;;
  $'\n' | $'\r' | "")
    tmux switch-client -t "${name_arr[$cursor]}"
    exit 0
    ;;
  esac
  ((cursor < 1)) && cursor=1
  ((cursor > ${#name_arr[@]})) && cursor=${#name_arr[@]}
done
