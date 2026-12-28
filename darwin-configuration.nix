{ lib, pkgs, username, ... }:

{
  imports = [
    ./modules/homebrew.nix
  ];

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };
  };

  nixpkgs = {
    hostPlatform = "aarch64-darwin";

    config.allowUnfreePredicate = pkg:
      builtins.elem (lib.getName pkg) [
        "copilot-language-server"
        "cursor-cli"
        "intelephense"
        "terraform"
      ];
  };

  environment.systemPackages = with pkgs; [
    vim
  ];

  programs.zsh.enable = true;

  # eMudhra 中間CA秘密鍵漏洩（2026-10）への対処。nixpkgs の CA バンドルから上位ルートを除外する
  # emSign ECC Root CA - G3 は nss 3.131.1 で上流から削除済み（残すと「blocklist にあるが存在しない」でビルドが失敗する）。
  security.pki.caCertificateBlacklist = [
    "Comodo AAA Services root"
  ];

  security.pam.services.sudo_local = {
    touchIdAuth = true;
    reattach = true;
  };

  system = {
    primaryUser = username;
    stateVersion = 6;

    # 電源管理設定（VPN維持と画面ロックを両立させる）
    activationScripts.postActivation.text = lib.mkAfter ''
      echo "setting pmset power management..."
      # AC電源時はシステムスリープを無効化しVPN接続を維持する
      /usr/bin/pmset -c sleep 0
      # AC電源時は蓋を閉じてもスリープしない（clamshell運用）
      /usr/bin/pmset -c disablesleep 1
      # 全電源で3分後に画面オフ（離席時のセキュリティ確保、システムは眠らせない）
      /usr/bin/pmset -a displaysleep 3
      # バッテリー時はシステムスリープが有効なのでディスクスリープも非0にする
      # （sleep が非0なのに disksleep が0だと pmset が警告を出すため）
      /usr/bin/pmset -b disksleep 10
    '';

    defaults = {
      NSGlobalDomain = {
        ApplePressAndHoldEnabled = false;
        InitialKeyRepeat = 15;
        KeyRepeat = 2;
        "com.apple.trackpad.enableSecondaryClick" = false;
      };

      dock = {
        autohide = true;
        mru-spaces = false;
        show-recents = false;
      };

      finder = {
        AppleShowAllExtensions = true;
        FXPreferredViewStyle = "Nlsv";
        ShowPathbar = true;
      };

      trackpad = {
        Clicking = true;
        TrackpadRightClick = false;
        TrackpadCornerSecondaryClick = 0;
        TrackpadThreeFingerDrag = false;
      };

      screencapture.location = "~/Screenshots";
    };
  };
}
