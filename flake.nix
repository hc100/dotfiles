{
  description = "Reproducible macOS and user environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Freeze HashiCorp packages at the pre-update revision until explicitly reviewed.
    # https://www.aikido.dev/blog/stolen-hashicorp-release-keys-users-at-risk
    nixpkgs-hashicorp.url = "github:NixOS/nixpkgs/15f4ee454b1dce334612fa6843b3e05cf546efab";

    # gh だけ新しい nixpkgs から取得する（gh event listen は gh 2.105.0 以降）。
    # メインの nixpkgs の gh は 2.106.1 だが、より新しい 2.108.0 を使うためこの input を残す。
    # メインの nixpkgs の gh が 2.108.0 以上になったらこの input と overlay を削除する。
    nixpkgs-gh.url = "github:NixOS/nixpkgs/08188e72276848880a783b2a36619fe3766f3173";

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
      # Keep a current Homebrew release; 7.0.4 cannot parse `zap :not_required`.
      inputs.brew-src = {
        url = "github:Homebrew/brew/7.0.20";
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
      nixpkgs-hashicorp,
      nixpkgs-gh,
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

              # Import the old package set as a whole to preserve Terraform's
              # source, dependencies and output, even when the main nixpkgs updates.
              # gh は nixpkgs-gh へ差し替える（home-manager.useGlobalPkgs = true のため home.nix の pkgs.gh も同じ）。
              nixpkgs.overlays = [
                (final: prev: {
                  gh = nixpkgs-gh.legacyPackages.${system}.gh;
                  terraform = (import nixpkgs-hashicorp {
                    inherit system;
                    config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "terraform";
                  }).terraform;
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
