#!/usr/bin/env bash
# <F12> が tmux の root key table に取られず nvim まで届くことを, 実 tmux クライアントの
# キー入力で確認する. home/nvim/tests/check-f12-live.sh は tmux を -f /dev/null で起動する
# ため, tmux.conf 側の回帰はここでしか見えない.
#
# tmux send-keys は pane に直接キーを注入するので, この確認には使えない.
# ここでは pty 経由で実クライアントのバイト列 (xterm の F12 = ESC [ 24 ~) を流す.
#
# Usage: ./home/nvim/tests/check-f12-tmux-key.sh
# 終了コード: 0 = 全通過 / 1 = 失敗あり / 2 = 実行不能 (nvim / tmux / script / git が無い 等)
set -uo pipefail

testdir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$testdir/../../.." && pwd)

for c in nvim tmux script git; do
  if ! command -v "$c" >/dev/null 2>&1; then
    echo "$c が見つかりません" >&2
    exit 2
  fi
done

work=$(mktemp -d)
socks=()
cleanup() {
  for s in "${socks[@]:-}"; do
    timeout 10 tmux -L "$s" kill-server >/dev/null 2>&1
  done
  rm -rf "$work"
}
trap cleanup EXIT

# nvim 側のマーカー. <F12> が pane まで届くと行として挿入される.
cat >"$work/map.vim" <<'VIM'
nnoremap <F12> :0put ='F12-REACHED-NVIM'<CR>
VIM

# 実クライアントを 1 回だけ起動して F12 を打ち, pty 出力をログに取る.
# $1 = タグ, $2 = tmux の -f に渡すファイル (空ならデフォルト設定を無視して /dev/null)
probe() {
  local tag="$1" conf="$2"
  local sock="f12key-$$-$tag" log="$work/$tag.log"
  socks+=("$sock")
  mkfifo "$work/$tag.in"
  ( sleep 6; printf '\033[24~'; sleep 3 ) >"$work/$tag.in" &
  timeout 20 env TERM=xterm-256color script -qfc \
    "tmux -L $sock -f $conf new-session -s p -x 70 -y 22 'nvim -u NONE -S $work/map.vim'" \
    /dev/null >"$log" 2>&1 <"$work/$tag.in"
  timeout 10 tmux -L "$sock" kill-server >/dev/null 2>&1
  wait >/dev/null 2>&1
  cat "$log"
}

fails=0
pass=0
ok() { pass=$((pass + 1)); echo "PASS $1"; }
ng() { fails=$((fails + 1)); echo "FAIL $1 :: ${2:-}"; }

# [1] 適用される tmux 設定に root table (または -n) の F12 バインドが無いこと.
# home/tmux.nix.backup は home-manager が適用しないファイルなので除外する.
stolen=$(grep -rnE '^[[:space:]]*bind-key[[:space:]]+(-T[[:space:]]+root[[:space:]]+|-n[[:space:]]+)F12' \
  "$repo/home/tmux" "$repo/home.nix" "$repo/home/tmux.nix" 2>/dev/null | grep -v '\.backup:')
[ -z "$stolen" ] && ok "tmux 設定に root/-n の F12 バインドが無い" || ng "tmux 設定が F12 を取っている" "$stolen"

# [2] 再現の前提. 過去の設定に実際に root F12 が入っていたこと.
if git -C "$repo" show 842ccbd:home/tmux/tmux.conf 2>/dev/null | grep -q 'bind-key -T root F12'; then
  ok "842ccbd の tmux.conf には root F12 が入っていた (再現の前提)"
else
  ng "842ccbd の tmux.conf に root F12 が見つからない" "コミットが変わっていればこの check の前提を見直す"
fi

# [3] root F12 が無い設定では, 実クライアントの F12 が nvim に届く.
# ユーザーの ~/.tmux.conf を読みたくないので -f /dev/null (tmux の既定) で見る.
log=$(probe no-f12 /dev/null)
printf '%s' "$log" | grep -q 'F12-REACHED-NVIM' \
  && ok "root F12 無しで F12 が nvim に届く" || ng "root F12 無しで F12 が nvim に届かない" "$(printf '%s' "$log" | tr -d '\r' | tail -3)"

# [4] root F12 を戻すと, 同じ入力が tmux に吸われて nvim には届かない.
# この check が空振りではないことを示す対照実験. action は元の if-shell の代わりに
# display-message にして, tmux がキーを処理したことを目に見える形にする.
cat >"$work/with-f12.conf" <<'CONF'
bind-key -T root F12 display-message "TMUX-TOOK-F12"
CONF
log=$(probe with-f12 "$work/with-f12.conf")
if printf '%s' "$log" | grep -q 'TMUX-TOOK-F12'; then
  printf '%s' "$log" | grep -q 'F12-REACHED-NVIM' \
    && ng "root F12 下有りで F12 が nvim にも届いている (probe が信用できない)" || ok "root F12 下有りで tmux が F12 を取ると再現"
else
  ng "root F12 下有りで tmux が F12 を取っていない (probe が機能していない)" "$(printf '%s' "$log" | tr -d '\r' | tail -3)"
fi

echo "== $pass passed, $fails failed =="
if [ "$fails" -gt 0 ]; then
  echo "FAILED" >&2
  exit 1
fi
echo "OK"
