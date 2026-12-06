# ホスト名や Flake ターゲットを変数化（引数で上書き可能）
host := `hostname`
flake_target := "."

default:
    @just --list

# Nix・Lua ファイルのフォーマット（ファイルを書き換える）
fmt:
    fd -e nix -X nixfmt
    stylua home/nvim/

# フォーマット差分チェック（ファイルを書き換えない）
fmt-check:
    fd -e nix -X nixfmt --check
    stylua --check home/nvim/

# Lint：Flake 評価 + Nix 静的解析 + Lua 静的解析
lint:
    nix flake check {{flake_target}}
    statix check .
    deadnix --no-lambda-pattern-names .
    selene home/nvim/

# 実際に適用せずビルドだけ通す（評価・ビルド確認）
build target=host:
    nixos-rebuild build --flake "{{flake_target}}#{{target}}"

# システム設定の適用（Home Manager も NixOS モジュール経由で同時適用）
switch target=host:
    sudo nixos-rebuild switch --flake "{{flake_target}}#{{target}}"

# フォーマット確認・Lint・ビルド検証をまとめて実行（エージェント向けゲート）
check target=host: fmt-check lint (build target)
