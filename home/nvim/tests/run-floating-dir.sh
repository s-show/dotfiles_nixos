#!/usr/bin/env bash
# home/nvim/tests/floating_dir_spec.lua を headless の Neovim で実行する.
# Usage: ./home/nvim/tests/run-floating-dir.sh
# 終了コード: 0 = 全通過 / 1 = 失敗あり / 2 = 実行不能 (nvim.dir が無い 等)
set -uo pipefail

testdir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
nvimroot=$(dirname -- "$testdir")
spec="$testdir/floating_dir_spec.lua"

if ! command -v nvim >/dev/null 2>&1; then
  echo "nvim が見つかりません" >&2
  exit 2
fi

# -u NONE: ユーザー設定（lazy 等）を読み込まない. plugin/dir.lua だけ必要なため手で読む.
out=$(
  timeout 180 nvim --headless -u NONE -i NONE \
    --cmd "set rtp^=${nvimroot}" \
    --cmd "set shm+=A cmdheight=20" \
    -c "runtime plugin/dir.lua" \
    -c "luafile ${spec}" \
    -c "qa!" 2>&1 | tr -d '\0'
)
printf '%s\n' "$out"

if printf '%s' "$out" | grep -q '^SKIP:'; then
  echo "SKIP: テストを実行できる Neovim (0.12+) がありません" >&2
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
