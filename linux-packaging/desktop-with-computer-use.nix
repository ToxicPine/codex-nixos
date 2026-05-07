{
  lib,
  stdenvNoCC,
  makeWrapper,
  nodejs,
  codexDesktop,
  computerUsePlugin,
  computerUseGnomeExtension ? null,
}:

let
  appId = codexDesktop.passthru.appId or "codex";
  runtimePath = codexDesktop.passthru.runtimePath;
  runtimeLibraryPath = codexDesktop.passthru.runtimeLibraryPath;
in

stdenvNoCC.mkDerivation {
  pname = "codex-desktop-with-computer-use";
  inherit (codexDesktop) version;

  nativeBuildInputs = [
    makeWrapper
    nodejs
  ];

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -R "${codexDesktop}/." "$out/"
    chmod -R u+w "$out"

    plugins_root="$out/share/codex-desktop/resources/plugins/openai-bundled"
    marketplace="$plugins_root/.agents/plugins/marketplace.json"
    mkdir -p "$plugins_root/plugins" "$plugins_root/.agents/plugins"
    rm -rf "$plugins_root/plugins/computer-use"
    cp -R "${computerUsePlugin}/share/codex-desktop/plugins/computer-use" \
      "$plugins_root/plugins/computer-use"
    node ${./scripts/update-marketplace.js} "$marketplace" computer-use present

    rm -f "$out/bin/codex-desktop"
    makeWrapper "$out/share/codex-desktop/codex-desktop-launcher" "$out/bin/codex-desktop" \
      --set CODEX_DESKTOP_APP_ROOT "$out/share/codex-desktop" \
      --set CODEX_DESKTOP_APP_ID "${appId}" \
      --set-default CODEX_WEBVIEW_PORT "5175" \
      --prefix PATH : "${runtimePath}" \
      --prefix LD_LIBRARY_PATH : "${runtimeLibraryPath}" \
      --prefix PATH : "/run/current-system/sw/bin" \
      --prefix PATH : "/etc/profiles/per-user/$(whoami)/bin"

    runHook postInstall
  '';

  passthru = codexDesktop.passthru // {
    baseDesktop = codexDesktop;
    computerUsePlugin = computerUsePlugin;
    computerUseGnomeExtension = computerUseGnomeExtension;
  };

  propagatedUserEnvPkgs =
    lib.optionals (computerUseGnomeExtension != null) [ computerUseGnomeExtension ];

  meta = codexDesktop.meta // {
    description = "AI coding workspace with Linux Computer Use integration";
  };
}
