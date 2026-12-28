{
  description = "Reproducible macOS and user environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # gh event listen（gh 2.105.0 以降）を使うため、gh だけ新しい nixpkgs から取得する。
    # メインの nixpkgs は据え置き、この input は gh の上書き専用。
    # gh 2.108.0 を含む nixos-unstable チャネルのコミット（2026-12-28 時点）に rev 固定する。
    nixpkgs-gh.url = "github:NixOS/nixpkgs/08188e72276848880a783b2a36619fe3766f3173";

    # eMudhra 中間CA漏洩の修正を含む go 1.26.10 を使うため、go だけ master コミットに rev 固定する。
    # nixos-unstable チャネルに修正版が入ったらこの input と overlay を削除する。
    nixpkgs-go.url = "github:NixOS/nixpkgs/f90fe9c8e5f774238c31a0241d3b2d84273e9d76";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew = {
      url = "git+https://github.com/zhaofengli/nix-homebrew";
      # 7.0.4 は cask の `zap :not_required` を解釈できないため上書き
      inputs.brew-src = {
        url = "github:Homebrew/brew/7.0.11";
        flake = false;
      };
    };

    xykong-tap = {
      url = "github:xykong/homebrew-tap";
      flake = false;
    };

    typewhisper-tap = {
      url = "github:TypeWhisper/homebrew-tap";
      flake = false;
    };

  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      nixpkgs-gh,
      nixpkgs-go,
      home-manager,
      nix-darwin,
      nix-homebrew,
      typewhisper-tap,
      xykong-tap,
      ...
    }:
    let
      system = "aarch64-darwin";
      pkgs = import nixpkgs {
        inherit system;
      };

      mkDarwinConfiguration =
        {
          hostname,
          username,
        }:
        nix-darwin.lib.darwinSystem {
          inherit system;

          specialArgs = {
            inherit username;
          };

          modules = [
            ./darwin-configuration.nix
            nix-homebrew.darwinModules.nix-homebrew
            home-manager.darwinModules.home-manager
            {
              users.users.${username}.home = "/Users/${username}";

              # gh のみ新しい nixpkgs（nixpkgs-gh）へ差し替える overlay。
              # home-manager.useGlobalPkgs = true のため home.nix の pkgs.gh もこれを参照する。
              nixpkgs.overlays = [
                (final: prev: {
                  gh = nixpkgs-gh.legacyPackages.${system}.gh;
                  # go を上書きすると Go 製パッケージが全てソースビルドになるため別名で追加する
                  go-pinned = nixpkgs-go.legacyPackages.${system}.go;
                })
              ];

              nix-homebrew = {
                enable = true;
                enableRosetta = true;
                user = username;
                autoMigrate = true;
                taps = {
                  "typewhisper/homebrew-tap" = typewhisper-tap;
                  "xykong/homebrew-tap" = xykong-tap;
                };
              };

              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "before-home-manager";
              home-manager.extraSpecialArgs = {
                inherit username;
              };
              home-manager.users.${username} = import ./home.nix;
            }
          ];
        };
    in
    {
      packages.${system} = {
        awsp = pkgs.callPackage ./packages/awsp.nix { };
        ccusage = pkgs.callPackage ./packages/ccusage.nix { };
        dev-browser = pkgs.callPackage ./packages/dev-browser.nix { };
        emacs-lolipop = pkgs.callPackage ./packages/emacs-lolipop.nix { };
        speca-cli = pkgs.callPackage ./packages/speca-cli.nix { };
      };

      darwinConfigurations = {
        hc100-macbook = mkDarwinConfiguration {
          hostname = "hc100-macbook";
          username = "k-ozaki";
        };

        work-macbook = mkDarwinConfiguration {
          hostname = "work-macbook";
          username = "ozaki-kyoichi";
        };
      };
    };
}
