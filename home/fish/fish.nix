_:
{
  programs.fish = {
    enable = true;

    interactiveShellInit = ''
      set -U fish_greeting ""
    '';

    functions = {
      notify-send = ''
        if test -n "$WSL_NOTIFY_SEND"
          "$WSL_NOTIFY_SEND" --category "$WSL_DISTRO_NAME" $argv
        else
          echo "Error: WSL_NOTIFY_SEND not set" >&2
          return 1
        end
      '';
    };

    shellAbbrs = { };
  };
}
