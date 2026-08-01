# tmux エージェント状態ダッシュボード

herdr (https://herdr.dev) の「AIエージェントの稼働状態をサイドバーに表示し、クリックでジャンプする」機能を、tmux 上で近い形で再現したもの。

## 仕組み

エージェントによって状態検出の方式が異なる。

- **Pi** (`pi_wrapper` 経由で起動): herdr の Pi integration (`herdr-agent-state.ts`) がイベント駆動で状態を Unix ソケットへ送ってくる。`agent_state_daemon` がそれを受信し、`pane.report_agent` の `state`（`working`/`blocked`/`idle`）と `agent` をそのままペインの user option に反映する。
- **Claude Code** (`claude_wrapper` 経由で起動): Claude Code の hooks は状態判定に使えないため（herdr 自身も一度採用してから撤退している）、`agent_state_daemon` が2秒ごとに `capture-pane` でペイン末尾を読み、スピナー文字や `esc to interrupt` → `working`、確認プロンプト（`Do you want to` 等）→ `blocked`、それ以外 → `idle` と判定する。

いずれも結果は tmux のペイン user option `@agent_status` (`working`/`blocked`/`idle`) と `@agent_kind` (`pi`/`claude`) に集約される。

## 使い方

- エージェントは通常どおり `pi_wrapper` / `claude_wrapper` 経由で起動するだけでよい（追加の操作は不要）。初回起動時に `agent_state_daemon` が自動的にバックグラウンドで立ち上がる。
- ウィンドウ名の左に状態アイコンが表示される: 🟡 working / 🔴 blocked / 🟢 idle。
- `prefix + A` で稼働中エージェントの一覧ポップアップ（fzf）を開き、選択した項目へ `switch-client`/`select-window`/`select-pane` でジャンプできる。

## できないこと

tmux は「1クライアント = 1セッションの画面」という構造上、herdr のようにセッションをまたいで常時表示される左サイドバーは作れない。代わりに `prefix + A` の呼び出し式ポップアップで代替している。

## 関連ファイル

- `home/scripts/agent_state_daemon.js`: ソケットサーバー + capture-pane ポーラーを兼ねる常駐デーモン
- `home/scripts/agent_picker.sh`: `prefix + A` から呼ばれる fzf 一覧ジャンプ
- `home/scripts/pi_wrapper.sh` / `home/scripts/claude_wrapper.sh`: 各エージェント起動時の配線
- `home/tmux/tmux.conf`: `window-status-format` のアイコン表示、`prefix + A` のキーバインド

## トラブルシューティング

- デーモンのログ: `/tmp/agent_state_daemon.log`
- ソケットパス: `/tmp/tmux-agent-state-$(whoami).sock`（存在しなければラッパー起動時に自動生成される）
- 手動で状態を確認: `tmux show-options -p -t <pane_id> @agent_status`
- Claude Code のヒューリスティックが誤判定する場合は `agent_state_daemon.js` 内の `SPINNER_RE`/`WORKING_RE`/`BLOCKED_RE` を実際の画面出力に合わせて調整する。
