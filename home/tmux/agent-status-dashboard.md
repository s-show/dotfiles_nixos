# tmux エージェント状態ダッシュボード（無効化済み）

> **このダッシュボードは無効化されています。**
> AI エージェントの稼働状態表示は tmux-pane-tree のサイドバーに移行しました。
> 現行の仕組みは末尾の「現在の構成」を参照してください。
> 以下は旧構成の記録です（スクリプト自体はリポジトリに残してあります）。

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

---

# 現在の構成: tmux-pane-tree

## 移行した理由

- tmux-pane-tree は herdr と同じ常時表示サイドバーを tmux 上で実現しており、`prefix + A` のポップアップによる代替が不要になった
- Claude Code の状態を `capture-pane` のヒューリスティックで推測する必要がなくなり、hooks によるイベント駆動の正確な状態が得られる
- 2秒ごとのポーリングが不要になった

## 仕組み

各エージェントの hook が `tmux_pane_tree_hook_<app>` を呼び、プラグインが
`~/.local/state/tmux-sidebar/pane-<pane_id>.json` に状態を書き込む。サイドバーは
それを読んでバッジ（⏳ running / ❓ needs-input / ✅ done / ❌ error）を描画する。

`tmux_pane_tree_hook_<app>` は `home.nix` の `tmux-pane-tree-hooks` が用意する
PATH 上のラッパーで、Nix ストア上のフック本体を `exec` するだけのもの。
プラグイン同梱の `install-agent-hooks.sh` は使っていない（tmux 設定を読むたびに
実行されてバックアップが増え、フックにストアパスを直書きするため
プラグイン更新で古いエントリが残るため）。

## 配線箇所

| エージェント | 設定ファイル | 内容 |
| --- | --- | --- |
| Claude Code | `~/.claude/settings.json` | `hooks` の 8 イベントに `tmux_pane_tree_hook_claude` |
| Codex | `~/.codex/config.toml` | `notify = ["tmux_pane_tree_hook_codex"]` |
| opencode | `home/opencode/plugins/tmux-pane-tree.js` | `tmux_pane_tree_hook_opencode` を spawn |
| Pi | `~/.pi/agent/extensions/tmux-pane-tree.ts` | `tmux_pane_tree_hook_pi` を exec |

`~/.claude/settings.json`・`~/.codex/config.toml`・`~/.pi/agent/extensions/` は
Nix 管理外の通常ファイルなので、リポジトリには含まれない。

## 使い方

- `prefix + t` : サイドバーの表示/非表示
- `prefix + T` : サイドバーにフォーカス
- サイドバー内で `C-o` / `C-i` : ジャンプ履歴を戻る/進む

## トラブルシューティング

- 状態ファイルを直接確認: `cat ~/.local/state/tmux-sidebar/pane-%<n>.json`
- フック単体の動作確認: `echo '{"hook_event_name":"Notification","notification_type":"permission","message":"test"}' | tmux_pane_tree_hook_claude`
  （tmux ペイン内で実行すること。`$TMUX_PANE` から対象ペインを決めるため）
- ラッパーの解決先: `readlink -f "$(command -v tmux_pane_tree_hook_claude)"`
