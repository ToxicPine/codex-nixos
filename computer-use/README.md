# Computer Use Component

Computer Use is an optional sibling component, separate from `linux-packaging/`.

`linux-packaging/` is for adapting Codex Desktop itself. `computer-use/` is for packaging the Linux Computer Use backend, its Codex plugin payload, and the optional GNOME Shell extension used for targeted window control.

## Outputs

The root flake should expose two Computer Use packages:

- `codex-computer-use-plugin`: complete bundled-plugin directory consumed by `codex-desktop-with-computer-use`; this builds the Rust backend and owns the plugin manifest, MCP server config, assets, and backend binary.
- `codex-computer-use-gnome-extension`: GNOME Shell extension files for declarative installation.

The baseline desktop package must not depend on any Computer Use output.

## Internal Shape

Computer Use has four pieces:

- Codex plugin metadata: `.codex-plugin/plugin.json`.
- MCP server config: `.mcp.json`.
- Linux backend implementation: the `codex-computer-use-linux` Rust binary.
- GNOME Shell extension: `codex-window-control@openai.com`, used only for GNOME window listing/focus support.

The plugin metadata and `.mcp.json` belong together in the `codex-computer-use-plugin` derivation. They define one Codex plugin and tell Codex how to start the MCP server from inside that plugin directory.

The Rust backend is built as part of `codex-computer-use-plugin`, then installed into the plugin directory under `bin/`. There is no separate root package for the backend unless a future use case needs one.

The GNOME Shell extension should be packaged separately because it is desktop-environment integration, not part of the MCP protocol or plugin metadata. It should be available for NixOS/Home Manager users who want declarative GNOME extension installation.

## Plugin Package

The plugin package should expose the complete runtime plugin unit:

```text
$out/share/codex-desktop/plugins/computer-use/
```

That directory should contain:

```text
.codex-plugin/plugin.json
.mcp.json
bin/codex-computer-use-linux
assets/app-icon.png
```

The derivation should build the Rust crate, install the resulting backend binary into `bin/`, and wrap it with runtime `PATH` entries for commands the backend shells out to.

Expected runtime command inputs:

- `glib`: `gsettings`, `gdbus`
- `systemdMinimal`: `busctl`
- `procps`: `pgrep`
- `ydotool`: fallback input synthesis
- GNOME extension tooling when available: `gnome-extensions`

Optional compositor/session tools such as `hyprctl` should stay optional. The package should not force a Hyprland or GNOME dependency just because the backend can use those integrations.

The backend may still know the extension UUID and can report whether the extension is active. The plugin should not require the extension package to run.

The `.mcp.json` command should remain relative to the plugin directory:

```json
{
  "mcpServers": {
    "computer-use": {
      "command": "./bin/codex-computer-use-linux",
      "args": ["mcp"],
      "cwd": "."
    }
  }
}
```

This keeps the plugin relocatable after the desktop derivation copies it into the app bundle.

The `.mcp.json` file belongs in this plugin package. It should not be split into a backend-only output.

## GNOME Extension Package

The GNOME extension package should expose the extension files as data, not as a running service:

```text
$out/share/gnome-shell/extensions/codex-window-control@openai.com/metadata.json
$out/share/gnome-shell/extensions/codex-window-control@openai.com/extension.js
```

The package should not enable the extension itself. Enabling is user/session configuration and belongs in the user's NixOS or Home Manager configuration.

If installed and enabled, the extension provides a GNOME window-list/focus backend. If absent, Computer Use can still use AT-SPI, screenshots, portals, and `ydotool` where available.

## Desktop Integration

`codex-desktop-with-computer-use` is a composition derivation layered on top of the baseline `codex-desktop` output:

```nix
codexDesktop = self.packages.${system}.codex-desktop;
computerUsePlugin = self.packages.${system}.codex-computer-use-plugin;
computerUseGnomeExtension = self.packages.${system}.codex-computer-use-gnome-extension;
```

The composition derivation should:

1. Copy the baseline desktop package output.
2. Copy the plugin payload into `resources/plugins/openai-bundled/plugins/computer-use`.
3. Add the `computer-use` entry to the generated `openai-bundled` marketplace.
4. Recreate the launcher wrapper so `CODEX_DESKTOP_APP_ROOT` points at the composed output.

The baseline `codex-desktop` derivation should not accept a Computer Use plugin argument. It should ensure the generated marketplace does not list Computer Use.

The GNOME extension package is a dependency of the variant for discoverability and downstream configuration. It is not copied into the Electron app bundle.

## Boundary

Belongs in `computer-use/`:

- Rust MCP backend source and build logic.
- Plugin payload derivation, including plugin manifest, `.mcp.json`, assets, and copied backend binary.
- GNOME Shell extension source and derivation.
- Backend wrapper/runtime command dependencies.

Belongs in `linux-packaging/`:

- Patches to extracted Codex Desktop ASAR/webview bundles.
- Marketplace generation logic inside the assembled desktop app.
- Final copying of the plugin payload into the app bundle.
- NixOS Electron/ELF patching and app launcher behavior.

## Runtime Reality

Nix can package binaries and put helper commands on `PATH`; it cannot grant session permissions.

Users may still need:

- AT-SPI/accessibility enabled in the desktop session.
- A working XDG Desktop Portal implementation.
- `ydotoold` running with `/dev/uinput` access if portal input is unavailable.
- GNOME Shell extension enablement or GNOME Introspect permission for targeted window control.

The package provides the helper binaries it can guarantee at build time. Session permissions and desktop-specific enablement remain user/session configuration, not hidden dependencies of the Electron package.
