#!/usr/bin/env bash
# tmux 上で AI エージェントが動いているペインを一覧表示し、
# 選択したペインへ即座にジャンプする (herdr のサイドバー相当)。
# display-popup -E から呼び出される想定。

set -eu

status_icon() {
  case "$1" in
    working) echo "🟡" ;;
    blocked) echo "🔴" ;;
    idle)    echo "🟢" ;;
    *)       echo "  " ;;
  esac
}

rows=()
while IFS=$'\t' read -r target agent_kind agent_status; do
  [ -n "$agent_kind" ] || continue
  icon=$(status_icon "$agent_status")
  rows+=("$icon $agent_kind  $target")
done < <(tmux list-panes -a -F "#{session_name}:#{window_index}.#{pane_index}	#{@agent_kind}	#{@agent_status}")

if [ "${#rows[@]}" -eq 0 ]; then
  echo "動作中のエージェントは見つかりませんでした (Enterで閉じます)"
  read -r _
  exit 0
fi

selected=$(printf '%s\n' "${rows[@]}" | fzf --ansi --prompt="agent > " --height=100%)
[ -n "$selected" ] || exit 0

target=$(printf '%s\n' "$selected" | awk '{print $NF}')
session="${target%%:*}"

tmux switch-client -t "$session"
tmux select-window -t "$target"
tmux select-pane -t "$target"
