{
  lib,
  stdenv,
  fetchurl,
  asar,
  autoPatchelfHook,
  electron,
  makeDesktopItem,
  makeWrapper,
  nodejs,
  p7zip,
  busybox,
  copyDesktopItems,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libglvnd,
  libnotify,
  libpulseaudio,
  libxkbcommon,
  mesa,
  nspr,
  nss,
  pango,
  systemdMinimal,
  wayland,
  xdg-utils,
  zlib,
  libX11,
  libXScrnSaver,
  libXcomposite,
  libXcursor,
  libXdamage,
  libXext,
  libXfixes,
  libXi,
  libXrandr,
  libXtst,
  libxcb,
  stdenvNoCC,
  nativeNodeModules,
}:

let
  pname = "codex-desktop";
  version = "unstable-2026-05-02";
  appId = "codex";
  electronMajor = lib.versions.major electron.version;

  codexDmg = fetchurl {
    url = "https://persistent.oaistatic.com/codex-app-prod/Codex.dmg";
    hash = "sha256-WSs2iN4Ojk0Ky2FlGsOc8CayZaFHio9Wse+YbpFUE2Y=";
  };

  desktopItem = makeDesktopItem {
    name = appId;
    desktopName = "Codex";
    genericName = "AI coding workspace";
    comment = "Manage coding agents, projects, and code reviews";
    exec = "codex-desktop %u";
    icon = appId;
    terminal = false;
    categories = [
      "Development"
      "IDE"
    ];
    keywords = [
      "Automation"
      "ChatGPT"
      "Diff"
      "Git"
      "OpenAI"
      "Programming"
      "Review"
      "Worktree"
    ];
    mimeTypes = [
      "x-scheme-handler/codex"
      "x-scheme-handler/codex-browser-sidebar"
    ];
    startupNotify = true;
    startupWMClass = appId;
  };

  runtimeLibs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    libX11
    libXScrnSaver
    libXcomposite
    libXcursor
    libXdamage
    libXext
    libXfixes
    libXi
    libXrandr
    libXtst
    libdrm
    libgbm
    libglvnd
    libnotify
    libpulseaudio
    libxcb
    libxkbcommon
    mesa
    nspr
    nss
    pango
    stdenv.cc.cc.lib
    systemdMinimal
    wayland
    zlib
  ];

  runtimeLibraryPath = lib.makeLibraryPath runtimeLibs;
  runtimePath = lib.makeBinPath [
    busybox
    electron
    xdg-utils
  ];

  nodeModulesRemovals = import ./node-modules-removals.nix { inherit lib; };
  nodeModulesReplacements = import ./node-modules-replacements.nix { inherit lib; };

  payload = stdenv.mkDerivation {
    pname = "codex-desktop-payload";
    inherit version;

    src = ./.;

    nativeBuildInputs = [
      asar
      nodejs
      p7zip
    ];

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      work="$TMPDIR/codex-desktop-work"
      dmg_extract="$work/dmg"
      asar_extract="$work/app.asar.contents"
      mkdir -p "$dmg_extract" "$asar_extract" "$out/share/codex-desktop/resources"

      seven_zip_status=0
      if 7z x -y -snl ${codexDmg} -o"$dmg_extract" > "$work/7z.log" 2>&1; then
        :
      else
        seven_zip_status="$?"
      fi
      app_dir="$(find "$dmg_extract" -maxdepth 4 -type d -name '*.app' | head -n 1)"
      if [ -z "$app_dir" ]; then
        cat "$work/7z.log" >&2
        echo "could not find .app bundle in Codex.dmg" >&2
        exit 1
      fi
      if [ "$seven_zip_status" -ne 0 ]; then
        echo "7z exited with status $seven_zip_status after extracting the app bundle; continuing" >&2
      fi

      resources_dir="$app_dir/Contents/Resources"
      test -f "$resources_dir/app.asar"

      asar extract "$resources_dir/app.asar" "$asar_extract"
      if [ -d "$resources_dir/app.asar.unpacked" ]; then
        cp -R "$resources_dir/app.asar.unpacked/." "$asar_extract/"
      fi

      find "$asar_extract" -name 'sparkle.node' -delete
      ${nodeModulesRemovals.shellScript {
        targetNodeModules = ''"$asar_extract/node_modules"'';
        packages = [ "sparkle-darwin" ];
      }}
      ${nodeModulesReplacements.shellScript {
        targetNodeModules = ''"$asar_extract/node_modules"'';
        replacements = map (packageName: {
          inherit packageName;
          sourceNodeModules = "${nativeNodeModules}/node_modules";
        }) [
          "better-sqlite3"
          "node-pty"
        ];
      }}

      node $src/scripts/patch-linux-window-ui.js \
        --report-json "$work/patch-report.json" \
        "$asar_extract"

      node - "$asar_extract/package.json" <<'NODE'
      const fs = require("fs");
      const packagePath = process.argv[2];
      const packageJson = JSON.parse(fs.readFileSync(packagePath, "utf8"));
      packageJson.desktopName = "codex.desktop";
      packageJson.codexLinuxElectronMajor = "${electronMajor}";
      fs.writeFileSync(packagePath, `''${JSON.stringify(packageJson, null, 2)}\n`);
NODE

      mkdir -p "$out/share/codex-desktop/content/webview"
      if [ -d "$asar_extract/webview" ]; then
        cp -R "$asar_extract/webview/." "$out/share/codex-desktop/content/webview/"
        if [ -f "$out/share/codex-desktop/content/webview/index.html" ]; then
          if grep -q "startup-background: transparent" "$out/share/codex-desktop/content/webview/index.html"; then
            substituteInPlace "$out/share/codex-desktop/content/webview/index.html" \
              --replace "startup-background: transparent" "startup-background: #1e1e1e"
          fi
        fi
      fi

      if [ -d "$resources_dir/plugins/openai-bundled" ]; then
        mkdir -p "$out/share/codex-desktop/resources/plugins"
        cp -R "$resources_dir/plugins/openai-bundled" \
          "$out/share/codex-desktop/resources/plugins/openai-bundled"
        find "$out/share/codex-desktop/resources/plugins/openai-bundled" \
          -name '*:com.apple.*' -delete
      fi

      if [ -f "$resources_dir/node" ]; then
        install -Dm0755 "$resources_dir/node" "$out/share/codex-desktop/resources/node"
      fi
      if [ -f "$resources_dir/node_repl" ]; then
        install -Dm0755 "$resources_dir/node_repl" "$out/share/codex-desktop/resources/node_repl"
      fi

      mkdir -p "$out/share/codex-desktop/resources"
      (cd "$asar_extract" && find . -type f | LC_ALL=C sort | sed 's#^\./##') \
        > "$work/app.asar.ordering"
      asar pack "$asar_extract" "$out/share/codex-desktop/resources/app.asar" \
        --ordering "$work/app.asar.ordering" \
        --unpack "{*.node,*.so,*.dylib}"

      icon=""
      if [ -d "$asar_extract/webview/assets" ]; then
        icon="$(find "$asar_extract/webview/assets" -maxdepth 1 -type f -name 'app-*.png' | head -n 1)"
      fi
      if [ -n "$icon" ]; then
        install -Dm0644 "$icon" "$out/share/codex-desktop/${appId}.png"
      elif [ -f "$src/assets/codex.png" ]; then
        install -Dm0644 "$src/assets/codex.png" "$out/share/codex-desktop/${appId}.png"
      fi

      runHook postInstall
    '';
  };
in

stdenvNoCC.mkDerivation {
  inherit pname version;

  src = payload;

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
    nodejs
  ];

  buildInputs = runtimeLibs;

  desktopItems = [ desktopItem ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share" "$out/bin"
    cp -R "$src/share/codex-desktop" "$out/share/codex-desktop"
    chmod -R u+w "$out/share/codex-desktop"

    marketplace="$out/share/codex-desktop/resources/plugins/openai-bundled/.agents/plugins/marketplace.json"
    if [ -f "$marketplace" ]; then
      rm -rf "$out/share/codex-desktop/resources/plugins/openai-bundled/plugins/computer-use"
      node ${./scripts/update-marketplace.js} "$marketplace" computer-use absent
    fi

    if [ -f "$out/share/codex-desktop/${appId}.png" ]; then
      install -Dm0644 "$out/share/codex-desktop/${appId}.png" \
        "$out/share/icons/hicolor/256x256/apps/${appId}.png"
    fi

    install -Dm0755 ${./scripts/codex-desktop-launcher.sh} \
      "$out/share/codex-desktop/codex-desktop-launcher"
    patchShebangs "$out/share/codex-desktop/codex-desktop-launcher"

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

  passthru = {
    inherit
      appId
      payload
      runtimeLibraryPath
      runtimePath
      ;
  };

  meta = {
    description = "AI coding workspace for managing agents, projects, and code reviews";
    homepage = "https://openai.com/codex/";
    license = lib.licenses.unfreeRedistributable;
    mainProgram = "codex-desktop";
    platforms = lib.platforms.linux;
  };
}
