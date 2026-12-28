{
  buildNpmPackage,
  fetchurl,
}:

buildNpmPackage rec {
  pname = "speca-cli";
  version = "0.9.2";

  src = fetchurl {
    url = "https://registry.npmjs.org/speca-cli/-/speca-cli-${version}.tgz";
    hash = "sha256-Kz/OINfFp6xdrDMWJze4Pf1ySymF8gTRo7iPTCmkf84=";
  };

  postPatch = ''
    cp ${./speca-cli-package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-/XdriNJldZvFHEkJUiS8bGz4qyHzX0tVtI5LN/mU8UU=";

  npmFlags = [ "--ignore-scripts" ];

  dontNpmBuild = true;
}
