#!/usr/bin/env bash
# F12 のフローティングターミナルを実 tmux + 実 nvim で確認する.
# 長時間コマンド (pnpm run dev の代役の node サーバ) を float で走らせ,
# F12 で隠している間もプロセスが動き続け, もう一度 F12 で同じ float に戻ることを見る.
# Usage: ./home/nvim/tests/check-f12-live.sh
# 終了コード: 0 = 全通過 / 1 = 失敗あり / 2 = 実行不能 (nvim / tmux / node / curl が無い 等)
set -uo pipefail

testdir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
nvimroot=$(dirname -- "$testdir")
init=$nvimroot/init.lua

for c in nvim tmux node curl; do
  if ! command -v "$c" >/dev/null 2>&1; then
    echo "$c が見つかりません" >&2
    exit 2
  fi
done

work=$(mktemp -d)
# float のシェルは /bin/sh に固定する (ユーザーの zsh 設定に依存させない).
# lazy.nvim は rtp を作り直すので, リポジトリの設定は XDG_CONFIG_HOME 経由で読ませる (プラグイン等の data は実環境のまま).
mkdir -p "$work/config" && ln -s "$nvimroot" "$work/config/nvim"
sock="f12-live-$$"
T() { timeout 10 tmux -L "$sock" -f /dev/null "$@"; }
# 自前の tmux サーバだけを止める. ユーザーの tmux には触れない.
cleanup() {
  timeout 10 tmux -L "$sock" kill-server >/dev/null 2>&1
  rm -rf "$work"
}
trap cleanup EXIT

cat >"$work/srv.js" <<'JS'
let ticks = 0;
setInterval(() => console.log(new Date().toISOString() + ' tick ' + (++ticks)), 1000);
require('http').createServer((q, r) => r.end('alive ticks=' + ticks + '\n'))
  .listen(Number(process.argv[2]), '127.0.0.1');
JS
port=$(node -e 'const s=require("net").createServer().listen(0,"127.0.0.1",()=>{console.log(s.address().port);s.close()})')

fails=0
pass=0
ok() { pass=$((pass + 1)); echo "PASS $1"; }
ng() { fails=$((fails + 1)); echo "FAIL $1 :: ${2:-}"; }

probe() { timeout 5 curl -s --max-time 3 "http://127.0.0.1:$port/" | sed -n 's/.*ticks=\([0-9]*\).*/\1/p'; }
cap() { T capture-pane -p -t "$sock:0"; }

T new-session -d -s "$sock" -x 140 -y 40 "env SHELL=/bin/sh XDG_CONFIG_HOME=$work/config nvim -u $work/config/nvim/init.lua" || { echo "tmux を起動できません" >&2; exit 2; }
sleep 6

T send-keys -t "$sock:0" F12
sleep 2
T send-keys -t "$sock:0" -l "node $work/srv.js $port"
T send-keys -t "$sock:0" Enter
sleep 3

shown=$(probe)
[ -n "$shown" ] && ok "float 表示中に port $port が応答 (ticks=$shown)" || ng "float 表示中に応答しない"

T send-keys -t "$sock:0" F12
sleep 2
hid1=$(probe)
sleep 3
hid2=$(probe)
[ -n "$hid1" ] && [ -n "$hid2" ] && ok "隠している間も port が応答 (ticks=$hid1, $hid2)" || ng "隠している間に応答しない" "$hid1 $hid2"
[ -n "$shown" ] && [ -n "$hid1" ] && [ -n "$hid2" ] && [ "$hid1" -gt "$shown" ] && [ "$hid2" -gt "$hid1" ] \
  && ok "隠している間 tick が増え続けた ($shown -> $hid1 -> $hid2)" || ng "tick が増えていない" "$shown $hid1 $hid2"

echo "--- capture (hidden) ---"
hidden=$(cap); printf '%s\n' "$hidden"
printf '%s' "$hidden" | grep -q 'tick [0-9]' && ng "隠した後も float が画面に残っている" || ok "隠した後 float の出力が画面に無い"

T send-keys -t "$sock:0" F12
sleep 2
echo "--- capture (restored) ---"
restored=$(cap); printf '%s\n' "$restored"
ticks=$(printf '%s' "$restored" | grep -oE 'tick [0-9]+' | awk '{print $2}')
first=$(printf '%s\n' "$ticks" | head -1)
if [ "$first" = 1 ] && [ "$(printf '%s\n' "$ticks" | wc -l)" -ge 8 ] \
  && [ "$(printf '%s\n' "$ticks" | awk 'NR>1 && $1!=p+1{b=1} {p=$1} END{print b+0}')" = 0 ]; then
  ok "同じ float に戻り tick 1 から連続した出力が見える"
else
  ng "復帰した float の出力が連続していない" "$(echo $ticks)"
fi

echo "== $pass passed, $fails failed =="
if [ "$fails" -gt 0 ]; then
  echo "FAILED" >&2
  exit 1
fi
echo "OK"
