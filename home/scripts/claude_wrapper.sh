#!/usr/bin/env bash

# 一時的に $EDITOR を `nvim_ime` に変更
# (exec でこのプロセスごと置き換わるため、元に戻す処理は不要。
#  export はこのラッパープロセス内でのみ有効で、呼び出し元のシェルには影響しない)
export EDITOR="nvim_ime"

# 稼働状態の表示は tmux-pane-tree のサイドバーに移行したため、
# agent_state_daemon による capture-pane ヒューリスティック判定は無効化した。
# 状態は Claude Code の hooks (~/.claude/settings.json の
# tmux_pane_tree_hook_claude) からイベント駆動で通知される。
# 詳細は home/tmux/agent-status-dashboard.md を参照。

# claude コマンドを実行（引数があれば引数も渡す）
#
# exec で起動する理由: 子プロセスとして起動すると tmux の
# #{pane_current_command} がラッパーの `bash` を報告してしまい、
# tmux-pane-tree のサイドバーが `bash` を非エージェントのコマンドとみなして
# ペインのラベルを `claude` ではなく `bash` と表示する。
# exec でプロセスを置き換えれば `claude` と報告される。
exec claude "$@"
