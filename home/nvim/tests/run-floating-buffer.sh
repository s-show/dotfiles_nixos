#!/usr/bin/env bash
# home/nvim/tests/floating_buffer_spec.lua を headless の Neovim で実行する.
# Usage: ./home/nvim/tests/run-floating-buffer.sh
# 終了コード: 0 = 全通過 / 1 = 失敗あり / 2 = 実行不能 (nvim が無い 等)
set -uo pipefail

testdir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
nvimroot=$(dirname -- "$testdir")
spec="$testdir/floating_buffer_spec.lua"

if ! command -v nvim >/dev/null 2>&1; then
  echo "nvim が見つかりません" >&2
  exit 2
fi

# -u NONE: ユーザー設定（lazy 等）を読み込まない. spec 内で setting.floating_buffer を読む.
# cmdheight: 一覧からの通知（? ヘルプ等）が :messages に残るよう広めにとるが,
# 取りすぎると headless の画面高 (24) を使い切り zs の水平分割が E36 になる.
out=$(
  timeout 180 nvim --headless -u NONE -i NONE \
    --cmd "set rtp^=${nvimroot}" \
    --cmd "set shm+=A cmdheight=10" \
    -c "luafile ${spec}" \
    -c "qa!" 2>&1 | tr -d '\0'
)
printf '%s\n' "$out"

if printf '%s' "$out" | grep -q '^SKIP:'; then
  echo "SKIP: テストを実行できる Neovim がありません" >&2
  exit 2
fi

summary=$(printf '%s' "$out" | grep -oE '== [0-9]+ passed, [0-9]+ failed ==' | tail -1)
if [ -z "$summary" ]; then
  echo "テストが途中で停止しました（要約行が見つかりません）" >&2
  exit 1
fi

failed=$(printf '%s' "$summary" | sed -E 's/.* ([0-9]+) failed ==/\1/')
if [ "$failed" -gt 0 ]; then
  echo "FAILED: $summary" >&2
  exit 1
fi
echo "OK: $summary"
