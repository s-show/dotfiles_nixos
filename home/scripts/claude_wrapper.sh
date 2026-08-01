#!/usr/bin/env bash

# スクリプト終了時（正常終了、エラー、割り込み等）に必ず export を実行して
# $EDITOR を `nvim` に戻す。また tmux のペイン内であれば、
# agent_state_daemon に付けてもらった状態マークも消しておく。
cleanup() {
  export EDITOR="nvim"
  if [ -n "${TMUX_PANE:-}" ]; then
    tmux set-option -p -t "$TMUX_PANE" -u @agent_kind 2>/dev/null || true
    tmux set-option -p -t "$TMUX_PANE" -u @agent_status 2>/dev/null || true
  fi
}
trap cleanup EXIT

# 一時的に $EDITOR を `nvim_ime` に変更
export EDITOR="nvim_ime"

# tmux のペイン内で実行している場合、agent_state_daemon の
# capture-pane ヒューリスティックスキャン対象としてこのペインを印付けする
if [ -n "${TMUX_PANE:-}" ]; then
  herdr_socket_path="/tmp/tmux-agent-state-$(whoami).sock"

  if [ ! -S "$herdr_socket_path" ]; then
    nohup agent_state_daemon >/tmp/agent_state_daemon.log 2>&1 &
    disown
  fi

  tmux set-option -p -t "$TMUX_PANE" @agent_kind claude
  tmux set-option -p -t "$TMUX_PANE" @agent_status working
fi

# claude コマンドを実行（引数があれば引数も渡す）
claude "$@"

# nvim の終了コードを保存して終了
exit $?
