{ pkgs, lib ? pkgs.lib }:

let
  emacsForLolipop = import (pkgs.path + "/pkgs/applications/editors/emacs/make-emacs.nix") {
    pname = "emacs-lolipop";
    version = "32.0.50-unstable-2026-12-10";
    variant = "mainline";

    # lolipop requires Emacs 31 after 48b80a1e2b98f22d8da21f7c89ecfd9861643408,
    # which introduced Fwindow_cursor_info. Keep tracking a pinned mainline snapshot.
    src = pkgs.fetchFromGitHub {
      owner = "emacs-mirror";
      repo = "emacs";
      rev = "ded982d4836cac3f5094511281d9972c1f8b61b5";
      hash = "sha256-8eiHyWWHleuz3oxNAmD+aoNgFQrrs6nRMiMVFOdWv2M=";
    };

    patches = _: [ ];

    meta = {
      description = "GNU Emacs mainline snapshot pinned for lolipop";
      homepage = "https://github.com/emacs-mirror/emacs";
      license = lib.licenses.gpl3Plus;
      platforms = lib.platforms.darwin;
      mainProgram = "emacs";
    };
  };
in
pkgs.callPackage emacsForLolipop {
  inherit (pkgs.darwin) sigtool;
  srcRepo = true;
  withImageMagick = true;
  withNativeCompilation = false;
}
