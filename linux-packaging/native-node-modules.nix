{
  lib,
  stdenv,
  buildNpmPackage,
  autoPatchelfHook,
  electron,
  gcc,
  gnumake,
  python3,
}:

buildNpmPackage {
  pname = "codex-desktop-native-node-modules";
  version = "41.3.0";

  src = ./native-node-modules;
  npmDepsHash = "sha256-ZyAeWCAln48ODfH+UTJpj0yMhLT/djDNvF4KBDa0KlE=";
  npmFlags = [ "--ignore-scripts" ];

  nativeBuildInputs = [
    autoPatchelfHook
    gcc
    gnumake
    python3
  ];

  buildInputs = [ stdenv.cc.cc.lib ];

  dontNpmBuild = true;

  buildPhase = ''
    runHook preBuild

    export npm_config_nodedir=${electron.headers}
    export npm_config_runtime=electron
    export npm_config_target=${electron.version}
    ./node_modules/.bin/electron-rebuild \
      --version ${electron.version} \
      --force \
      --types prod,dev,optional \
      --module-dir . \
      --dist-url=https://electronjs.org/headers

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/node_modules"
    cp -R node_modules/better-sqlite3 "$out/node_modules/better-sqlite3"
    cp -R node_modules/node-pty "$out/node_modules/node-pty"
    find "$out/node_modules" -name '*.dSYM' -prune -exec rm -rf {} +
    find "$out/node_modules" -name '*.mk' -delete

    runHook postInstall
  '';

  meta = {
    description = "Linux native Node modules for Codex Desktop Electron";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
