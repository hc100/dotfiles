{
  stdenvNoCC,
  fetchurl,
}:

# The npm package wraps this self-contained binary. Install it directly so
# startup never needs to download executable code into the Nix store.
stdenvNoCC.mkDerivation rec {
  pname = "dev-browser";
  version = "1.0.0";

  src = fetchurl {
    url = "https://registry.npmjs.org/dev-browser/-/dev-browser-${version}.tgz";
    hash = "sha256-j/iiiLVBMMNEieVSrYqIpgT9+fo24uV3lssZYjRxJoE=";
  };

  nativeBinary = fetchurl {
    url = "https://github.com/SawyerHood/dev-browser/releases/download/v${version}/dev-browser-darwin-arm64";
    hash = "sha256-JLqKiEGt0fFVdrKMV7bqeK3cf4go8jeds0YPeZPTDWM=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 "$nativeBinary" "$out/bin/dev-browser"
    mkdir -p "$out/share/dev-browser"
    cp -R README.md LICENSE docs skills "$out/share/dev-browser/"
    runHook postInstall
  '';

  meta = {
    description = "Browser automation CLI for coding agents";
    homepage = "https://github.com/SawyerHood/dev-browser";
    mainProgram = "dev-browser";
    platforms = [ "aarch64-darwin" ];
  };
}
