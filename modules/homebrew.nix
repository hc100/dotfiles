{ ... }:

{
  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      cleanup = "none";
      upgrade = false;
      # Use the supported nix-darwin setting instead of replacing its activation hook.
      extraEnv.HOMEBREW_NO_INSTALL_FROM_API = "1";
    };

    casks = [
      "1password"
      "1password-cli"
      "cyberduck"
      "discord"
      "figma"
      "ghostty"
      "github"
      "dockdoor"
      "hyperkey"
      "netnewswire"
      "obsidian"
      "ollama-app"
      "moom"
      "rar"
      "session-manager-plugin"
      "shottr"
      "slack"
      "typewhisper/tap/typewhisper"
      "xykong/tap/flux-markdown"
    ];
  };
}
