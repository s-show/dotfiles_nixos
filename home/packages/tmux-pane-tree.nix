{ pkgs, lib, ... }:

# tmux-pane-tree: ペイン/ウィンドウをツリー表示するサイドバープラグイン
# 公式は TPM か git clone での導入だが、この環境では tmux.conf に
# ストアパスを直書きしない方針のため mkTmuxPlugin でパッケージ化し、
# home.nix の tmuxPluginsToLoad 経由で plugins.conf に読み込ませる。
pkgs.tmuxPlugins.mkTmuxPlugin {
  pluginName = "tmux-pane-tree";
  version = "0.3.3";
  rtpFilePath = "tmux-pane-tree.tmux";

  src = pkgs.fetchFromGitHub {
    owner = "sandudorogan";
    repo = "tmux-pane-tree";
    rev = "8b2afa20f63c1979901acc6df6a104360deea388"; # tag 0.3.3
    hash = "sha256-IJeTX8Hj+ilKsEep+KdlnW/pwk747UrqB0ZIhKu84g4=";
  };

  # scripts/ 配下は #!/usr/bin/env bash と #!/usr/bin/env python3 で始まるため、
  # patchShebangs でストアパスに書き換えて実行時の PATH に依存しないようにする。
  # mkTmuxPlugin は strictDeps = true なので、patchShebangs --host が参照する
  # buildInputs 側に置く必要がある（nativeBuildInputs では置換されない）
  buildInputs = [
    pkgs.bash
    pkgs.python3
  ];

  # サイドバー UI は shebang ではなく `python3 foo.py` や `python3 - <<'PY'` の形で
  # 呼ばれており、実行時の PATH に python3 が無いと起動しない。
  # tmux の run-shell は最小限の環境で走るため、絶対パスに置換しておく。
  # (使用しているのは python3 標準ライブラリのみで、外部パッケージは不要)
  postInstall = ''
    find $target -name '*.sh' -type f \
      -exec sed -i 's|\bpython3\b|${pkgs.python3}/bin/python3|g' {} +
  '';

  meta = with lib; {
    description = "Tree-style sidebar for tmux panes and windows";
    homepage = "https://github.com/sandudorogan/tmux-pane-tree";
    license = licenses.mit;
    platforms = platforms.unix;
  };
}
