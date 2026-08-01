#!/usr/bin/env bash

# スクリプト終了時（正常終了、エラー、割り込み等）に必ず export を実行して
# $EDITOR を `nvim` に戻す
trap 'export EDITOR="nvim"' EXIT

# 一時的に $EDITOR を `nvim_ime` に変更
export EDITOR="nvim_ime"

# tmux のペイン内で実行している場合、herdr の Pi integration
# (herdr-agent-state.ts) が状態をソケット経由で通知できるようにする
if [ -n "${TMUX_PANE:-}" ]; then
  herdr_socket_path="/tmp/tmux-agent-state-$(whoami).sock"

  if [ ! -S "$herdr_socket_path" ]; then
    nohup agent_state_daemon >/tmp/agent_state_daemon.log 2>&1 &
    disown
  fi

  export HERDR_ENV=1
  export HERDR_SOCKET_PATH="$herdr_socket_path"
  export HERDR_PANE_ID="$TMUX_PANE"
fi

# claude コマンドを実行（引数があれば引数も渡す）
pi "$@"

# nvim の終了コードを保存して終了
exit $?
