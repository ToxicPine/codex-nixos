{
  lib,
  rustPlatform,
  makeWrapper,
  coreutils,
  glib,
  procps,
  systemdMinimal,
  ydotool,
}:

rustPlatform.buildRustPackage {
  pname = "codex-computer-use-plugin";
  version = "0.1.1-linux-alpha1";

  src = ./backend;
  cargoHash = "sha256-epnZLd8KUI6fonjswazdfn1nIPWBX++O0NdvIICUmuc=";

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ''
    plugin="$out/share/codex-desktop/plugins/computer-use"
    mkdir -p "$plugin/.codex-plugin" "$plugin/bin" "$plugin/assets"

    mv "$out/bin/codex-computer-use-linux" "$plugin/bin/codex-computer-use-linux-unwrapped"
    makeWrapper "$plugin/bin/codex-computer-use-linux-unwrapped" \
      "$plugin/bin/codex-computer-use-linux" \
      --prefix PATH : "${lib.makeBinPath [
        coreutils
        glib
        procps
        systemdMinimal
        ydotool
      ]}"

    install -Dm0644 ${../linux-packaging/assets/codex.png} "$plugin/assets/app-icon.png"
    install -Dm0644 ${./backend-plugin/plugin.json} "$plugin/.codex-plugin/plugin.json"
    install -Dm0644 ${./backend-plugin/mcp.json} "$plugin/.mcp.json"
  '';

  meta = {
    description = "Computer Use integration for Codex on Linux";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "codex-computer-use-linux";
  };
}
