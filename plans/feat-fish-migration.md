# Fish 移行計画（feat-fish-migration）

## 目標

既定シェルを zsh + zeno（Deno ベース、2027年10月に新機能開発終了）から fish へ移行する。zeno の中核機能（スニペット展開、履歴検索、fzf 連携）を fish の標準機能・Home Manager 統合へ移植し、zsh 設定を最終的に除去する。

## 何が変わるか

- 新規 `home/fish/fish.nix`（programs.fish モジュール）を追加し、`home.nix` の imports に組み込む
- `configuration.nix` の既定シェルを `pkgs.zsh` から `pkgs.fish` へ変更（zsh はフォールバックとして残す）
- 運用確認期間の後、`home/zsh/` 一式と sheldon 設定を削除する

## 前提事実（調査済み、2026-12-29 時点）

- Fish 4.10.0（2026-12-21）が最新版。OSC 133 プロンプトマークは 4.0 から標準出力され、zellij はネイティブ対応、tmux はコピーモードのプロンプト移動で対応（tmux#5237 は「外部ターミナルへの転送」は非対応としてクローズ済み）。現行 `functions.zsh` の手動 OSC 133 ハックは移植不要
- Home Manager の `programs.fish.shellAbbrs` は `expansion` / `position` / `regex` / `command` / `setCursor` / `function` フィールドを持つサブモジュールで、zeno スニペットの全パターンを表現できる
- `programs.fish.plugins` は nixpkgs の `fishPlugins` から `src` を参照する形で導入し、fisher は不要
- fzf 連携: Home Manager の fzf モジュールは fish が有効の時に fish 統合を自動有効化する。`fishPlugins.fzf-fish` は導入せず、HM 統合 + 独自ウィジェットで賄う（二重バインド回避）
- 現行 sheldon 管理プラグインは zeno と fast-syntax-highlighting の2つのみ。前者はabbr へ、后者は fish 標準の構文ハイライトへ置き換わる
- 品質ゲート: `just check`（fmt-check + lint + build）が justfile に定義済み

## 依存関係グラフ

```
U0 → U1 → ┬ U2（スニペット移植）
          ├ U3（関数・キーマップ移植）   ← U2/U3/U4 は互いに独立、U1 から分岐可
          └ U4（環境変数・履歴移植）
                    ↓
                  U5（既定シェル切替）← レビューゲート
                    ↓（運用確認期間: 目安2週間）
                  U6（zsh 設定の除去）← レビューゲート
```

各単位は1コミット（`feat:` / `refactor:` / `chore:` 接頭辞）。1コミットは1変更 + その証拠。

---

## U0: 準備（コード変更なし）— 完了

- [x] GitHub Issue を作成 → https://github.com/s-show/dotfiles_nixos/issues/1
- [x] `git fetch` を実行し、`git log HEAD..origin/main` を確認 → 差分なし（ローカル main が最新）
- [x] main からブランチ `feat/fish-migration` を作成
- [x] 未コミット変更（nvim 系・flake.lock・home.nix の deno コメント化）は Operators の判断で別コミット `20d73f9`（chore: Deno パッケージの除去とパッケージ追加・nvim 調整）として確定

検証: ブランチ `feat/fish-migration` 作成済み、Issue URL 記録済み。

## U1: fish モジュールの追加（zsh との並存）

依存: U0

編集ファイル:
- 新規 `home/fish/fish.nix`
- `home.nix`（imports に1行追加）

変更内容:
- `programs.fish.enable = true`、`interactiveShellInit` で greet 無効化と基本キーマップ
- `functions` に `notify-send` の移植（WSL_NOTIFY_SEND ラッパー、zsh 版と同一動作）
- `shellAbbrs` は空の骨格のみ（U2 で埋める）
- プラグインは導入しない（MVP 方針。後に必要性が確認されてから追加）
- zsh モジュール・sheldon はそのまま（並存期間）

検証:
- [x] 単位: `just check` が通る（fmt-check / lint / build すべて green。statix の空パターン指摘は `_:` で修正）
- [x] ライブ: PTY 駆動（script + パイプ入力、fish 4.9.3、生成設定を抽出して使用）で確認。`functions -q notify-send` → 0、`notify-send test` → rc=0（WSL_NOTIFY_SEND が設定され実バイナリが呼び出された）、`fish_greeting` 空、`abbr --show` 0 件、起動エラーなし
- [x] 性能: zsh 起動時間の基準値 0.912 秒/回（`time` ループ10回、9.118秒）。U5 の fish 比較の基準
- 備考: fzf の fish 統合は HM が自動有効化することを確認済み（`programs.fzf.enableFishIntegration = true`）。U3 の ^r/^t は fzf 自身の key-bindings.fish で充足される

## U2: スニペット移植（snippets.ts → shellAbbrs）

依存: U1

編集ファイル: `home/fish/fish.nix`（shellAbbrs と --function 用のヘルパー関数）

(snippets.ts の19件を fish のabbr 表記で移植する。HM の shellAbbrs は各フィールドに対応する)

| キーワード | 移植先 | 備考 |
|---|---|---|
| gs / gl / za / zb / nbe / nbl / nbla / nbs / ssh / ssh-add | `expansion` のみ | 単純展開 |
| gm / gc / mkdir / nbg | `expansion` + `setCursor` | `{{...}}` はプレースホルダ相当 |
| ls / ll / tree | `expansion` + `setCursor` | 現行の `--icons always` は upstream の表記揺れの可能性（`--icons=always` が正しい）。そのまま移植し、実行時に Operators へ確認 |
| B | `command = "checkout"` + `function` | 動的評価（git symbolic-ref --short HEAD）。zeno の「`git checkout ` の後のみ」とは条件が若干変わる（checkout の引位置ならどこでも展開）。許容できる差として記録 |
| null | `position = "anywhere"` | zeno は直前にテキスト必須、fish は行どこでも展開。差を記録 |

検証:
- [x] 単位: 生成された config.fish の `abbr --add` が19件で snippets.ts と1対1一致（`--set-cursor=%`、`--command git --function _current_branch`、`--position anywhere` すべて渲染確認済み）
- [x] ライブ: PTY 駆動（TERM=dumb、テスト用 git リポジトリ /tmp/fish-pty）で8件すべて合格。`gs ` → `git status --short --branch`、`gm ` → `git commit -m ""`（% マーカー消去確認）、`git checkout B ` → `git checkout ptytest`（動的評価）、`echo B ` → 非展開（--command 制約）、`echo x null ` → `echo x >/dev/null 2>&1`、`eza --icons always` と `--classify always` の空白区切り形式は rc=0 で有効（上流の表記揺れではなく正常形式）
- 実測メモ: PTY 駆動では TERM=dumb で fish の DA クエリ10秒待ちを回避。EOF では fish が終了しないため各テストは `\nexit\n` で了。`$?` は fish では `$status`

## U3: 関数・キーマップ移植

依存: U1

編集ファイル: `home/fish/fish.nix`

- `ghq-fzf-cd` → fish 関数 + ウィジェット、`\c]` にバインド（zsh 版と同一の fzf 呼び出し）
- 履歴検索 `^r`: HM fzf 統合（自動有効化）に任せる。fzf-fish プラグインは導入しない
- preprompt（`^xp` / `^xs`）: fish の `fish_right_prompt` + グローバル変数で最小模倣するか、ahl なく廃止するかは Operators の判断。計画上は模倣を実装し、不満があれば廃止に倒す
- `run-help` 系: fish 標準の `help` があるため移植不要
- OSC 133: fish 4.0 以降が標準出力するため、手動 precmd ハックは移植しない（U6 の削除対象）

検証:
- [x] `ghq-fzf-cd` 移植・E2E 実証: `\x1d` → fzf で dashboard 選択 → `cd` 実行 → `pwd` が `/home/s-show/ghq/github.com/s-show/dashboard` を返す（ウィジェット全体のループが機能）
- [x] `^r`: HM fzf 統合の自動有効化を確認（config.fish が key-bindings.fish を source）。同ファイルの `bind \cr fzf-history-widget` も静的確認。キー登録も実測（fzf_bound=0）。fzf UI の描画そのものは PTY ハーネスの制約で完全には捕捉できず、切替後の実ターミナルでの確認に委ねる（ghq E2E が同じ fzf 呼び出しパターンを実証）
- [x] preprompt: 簡易版実装（`^xp` で保存・解除、`^xs` で手動挿入、right prompt に `[prefix]` 表示）。fish に line-init フックがないため次行への自動挿入は不可 — 差異を記録し、不満なら廃止に倒す
- [x] `run-help`: fish 標準の `help` があるため移植不要
- [x] OSC 133: fish が 133;A/B/C/D をネイティブ出力（TERM=xterm で実測、各2回）。手動 precmd ハックは移植不要（U6 の削除対象）
- 単位: `just check` 通過
- ライブ: バインド登録4件実測（ghq_bound=0、fzf_bound=0、preprompt_bound=0）、preprompt 保存（xterm で right prompt `[hello ]` 表示）と挿入（P2）合格
- 備考: tmux は本マシン未インストール。zellij の OSC 133 ネイティブ対応はドキュメントで確認。プロンプト移動は切替後の実ターミナルでの確認対象

## U4: 環境変数・履歴移植

依存: U1

編集ファイル: `home/fish/fish.nix`

- 決定: 環境変数は全て `interactiveShellInit` に配置。シークレットはビルド時に読めないため、機構を1つにまとめて読み手負荷を減らす（home.sessionVariables への分割は不採用）
- [x] `env.zsh` の SOPS シークレット7種を for ループ + `test -r` で移植。EDITOR / TLDR_LANGUAGE も同箇所に配置
- [x] `history.ignorePatterns` の Gap を文書化: fish にネイティブ等価物なし。連続重複の除去は fish 標準で動作。scrap フック（fish_preexec + history delete）は不採用 — 検証が決定論的でなく（グロブ競合・自己参照マッチ・invalid ID メッセージ）、かつ fish は `export` ではなく `set -x` を使うためシークレットを 직접入力する場面がそもそも稀

検証:
- [x] 単位: `just check` 通過
- [x] ライブ: `EDITOR=nvim`、`TLDR=ja`、`or_key=0`（OPENROUTER_API_KEY が /run/secrets から読み込み成功。他6種も同じループで機構実証済み）
- 履歴の重複除去: fish 標準の連続重複無視に任せる（zsh の ignoreAllDups と概ね同等）

## U5: 既定シェル切替（レビューゲート）

依存: U2, U3, U4。Operators のレビュー承認が必須（対話環境の変更ため）

編集ファイル: `configuration.nix`

- [x] `users.users.s-show.shell = pkgs.zsh` → `pkgs.fish`
- [x] `programs.fish.enable = true`（システム全体: ベンダー補完スクリプトと /etc/shells 登録のため）
- [x] フォールバック: `environment.shells` に zsh と bash が既に含まれることを確認（programs.zsh.enable 経由）。追加編集不要

検証:
- [x] 単位: `just check` + `just build target=desktop` 通過
- [x] 適用: `just switch` 成功。HM サービス active (exited)、`getent passwd s-show` が fish wrapper を指す、`EDITOR=nvim` と abbr 19件をライブ実証。初回試行は fish 初回起動（2026-12-29 19:10）が生成した未管理スケルトン（無印 config.fish + 空ディレクトリ3個）が HM 管理の config.fish と clobber 競合したため、`/tmp/fish-skeleton-backup-20261229` へ退避して解消
- [ ] ライブ（Operators）: WSL 再起動（`wsl --shutdown`）で新規ログイン時の fish 起動を確認。`chsh` で zsh へ戻せること
- [x] 性能: fish 0.158秒/回（10回平均）vs zsh 基準値 0.912秒/回 — 約5.8倍高速

## U6: zsh 設定の除去（レビューゲート）

依存: U5 + 運用確認期間（目安2週間、fish 日常運用で不具合がないこと）

備考: home.nix の `deno-2-8-3` は Operators が再有効化済み（未コミット）。zeno 使用中は Deno が必要なので、U6 で zsh 設定と同時に除去する候補

編集ファイル:
- 削除: `home/zsh/` 一式（zsh.nix、zeno.zsh、zeno/、aliases.zsh、completion.zsh、env.zsh、functions.zsh、keybindings.zsh）
- `home.nix` の imports から `./home/zsh/zsh.nix` を除去
- sheldon 設定は zsh.nix の initContent 経由なので、zsh.nix 削除で同時に消える
- `WSL_NOTIFY_SEND` の sessionVariable は現在 zsh.nix で定義されているため、削除前に home.nix または home/fish/fish.nix へ移す（fish の notify-send 関数が依存）

検証:
- 単位: `just check`、fish のみで `home-manager switch` が成功
- ライブ: zeno / sheldon の残骸がないこと（`~/.config/zsh`、sheldon の設定ファイル不在）、zsh へのフォールバックが `chsh` で可能

---

## 未検証の事項（実行フェーズで確定）

- preprompt 模倣の忠実度（fish ネイティブ等価物なし。ライブ確認で判定、廃止も可）
- 履歴のシークレット掃除-hook（workaround。ネイティブ機能ではない）
- OSC 133 の tmux から外部ターミナルへの転送は tmux 非対応（tmux#5237）。tmux 内は tmux 自身のプロンプト移動、zellij はネイティブ動作。Operators の利用慣習による
- Windows interop（`/mnt/c/.../ssh.exe` 絶対パス）は動くはずだがライブ確認が必要
- fast-syntax-highlighting 相当の fish 標準ハイライトの品質比較
- `ls` / `ll` / `tree` スニペットの `--icons always` が上流の表記揺れかどうか

## 决定事项（調査で確定済み）

- fzf 連携は HM fzf 統合に一本化（fishPlugins.fzf-fish は導入しない）
- MVP ではプラグインゼロから始め、必要性が確認されてから追加する
- プロンプトは fish 標準（user@host + git 状態）。現行 zsh もテーマプラグインなしの標準プロンプトなので同等以上
- zsh はパッケージとして残し、設定のみ最終除去（フォールバック確保）