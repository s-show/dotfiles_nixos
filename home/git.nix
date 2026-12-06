{ pkgs, ... }:
{
  programs = {
    git = {
      enable = true;
      # delta = {
      #   enable = true;
      #   options = {
      #     side-by-side = true;
      #     syntax-theme = "GitHub";
      #     keep-plus-minus-markers = true;
      #   };
      # };
      settings = {
        user = {
          email = "s1shimz@gmail.com";
          name = "s-show";
        };
        delta = {
          navigate = true;
        };
        merge = {
          conflictStyle = "zdiff3";
        };
        core.sshCommand = "/mnt/c/Windows/System32/OpenSSH/ssh.exe";
      };
    };
    delta = {
      enable = true;
      enableGitIntegration = true;
    };
    # GitHub CLI
    gh = {
      enable = true;
      extensions = with pkgs; [
        gh-markdown-preview
      ];
      settings = {
        editor = "nvim";
      };
    };
  };
}
