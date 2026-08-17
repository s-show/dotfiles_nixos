#!/usr/bin/env bash

# 一時的に $EDITOR を `nvim_ime` に変更
# (exec でこのプロセスごと置き換わるため、元に戻す処理は不要。
#  export はこのラッパープロセス内でのみ有効で、呼び出し元のシェルには影響しない)
export EDITOR="nvim_ime"

# claude コマンドを実行（引数があれば引数も渡す）
#
# exec で起動する理由: 子プロセスとして起動すると tmux の
# #{pane_current_command} がラッパーの `bash` を報告してしまい、
# tmux-pane-tree のサイドバーが `bash` を非エージェントのコマンドとみなして
# ペインのラベルを `claude` ではなく `bash` と表示する。
# exec でプロセスを置き換えれば `claude` と報告される。
exec claude "$@"
