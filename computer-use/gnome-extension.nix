{
  lib,
  stdenvNoCC,
}:

stdenvNoCC.mkDerivation {
  pname = "codex-computer-use-gnome-extension";
  version = "0.1.0";

  src = ./gnome-extension;

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    extension="$out/share/gnome-shell/extensions/codex-window-control@openai.com"
    mkdir -p "$extension"
    cp -R "$src/." "$extension/"

    runHook postInstall
  '';

  meta = {
    description = "GNOME window-control bridge for Codex Computer Use";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
