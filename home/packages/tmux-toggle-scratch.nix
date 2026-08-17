{ pkgs, lib, ... }:

# tmux-toggle-scratch: スクラッチセッションをポップアップで開閉するプラグイン
# nixpkgs の tmuxPlugins に収載されていないため自前でパッケージ化する
# (home/tmux.nix.backup にあった定義を踏襲。rev は upstream HEAD と一致)
pkgs.tmuxPlugins.mkTmuxPlugin {
  pluginName = "tmux-toggle-scratch";
  rtpFilePath = "tmux-toggle-scratch.tmux";
  version = "28f9ab4";

  src = pkgs.fetchFromGitHub {
    owner = "momo-lab";
    repo = "tmux-toggle-scratch";
    rev = "28f9ab4f37cbb90a7da9419f14ab487648b22386";
    hash = "sha256-lzNMwf5o+Mg5vqLfdf+JU+MgetXbEyQQsPI+kRRnEIE=";
  };

  # 各スクリプトは #! /usr/bin/env bash で始まるため、patchShebangs で
  # ストアパスに書き換えて実行時の PATH に依存しないようにする。
  # mkTmuxPlugin は strictDeps = true なので、patchShebangs --host が参照する
  # buildInputs 側に置く必要がある（nativeBuildInputs では置換されない）
  buildInputs = [ pkgs.bash ];

  meta = with lib; {
    description = "Toggle a scratch session in a tmux popup";
    homepage = "https://github.com/momo-lab/tmux-toggle-scratch";
    license = licenses.mit;
    platforms = platforms.unix;
  };
}
