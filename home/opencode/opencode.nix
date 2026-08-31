{ pkgs, inputs, ... }:
{
  programs.opencode = {
    enable = true;
    package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode;
    settings = {
      model = "moonshotai/kimi-k2.6";
      autoupdate = true;
      permission = {
        bash = {
          "rm *" = "deny";
          "git push --force*" = "deny";
          "sudo *" = "deny";
          "dd *" = "deny";
          "mkfs*" = "deny";
          "format*" = "deny";
        };
      };
    };
    tui = {
      theme = "everforest";
      scroll_acceleration = {
        enabled = true;
      };
    };
  };
}
