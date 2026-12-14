{ ... }:

{
  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      cleanup = "none";
      upgrade = false;
      # Avoid Homebrew's cask JSON API during nix-darwin activation. Homebrew 5.1.7
      # can fail on empty API macOS dependency entries such as `depends_on macos: {}`.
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
