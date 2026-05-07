# Computer Use Split Decision

## Decision

Keep the Computer Use plugin split from the GNOME Shell extension. Do not create a Hyprland package split now.

## Why

`codex-computer-use-plugin` does not build against or wrap either `gnome-shell` or Hyprland. Its wrapper currently puts only general runtime helpers on `PATH`: `coreutils`, `glib`, `procps`, `systemdMinimal`, and `ydotool`.

The backend can use multiple runtime window backends:

- GNOME Shell Introspect over D-Bus.
- the optional Codex GNOME Shell extension over D-Bus.
- Hyprland through `hyprctl clients -j` and `hyprctl dispatch focuswindow`.

Those are runtime/session capabilities, not hard package dependencies. Missing GNOME or Hyprland support degrades targeted window listing/focus, but does not prevent the plugin binary from running. The backend also has other capabilities such as screenshots, portals, AT-SPI, and fallback input.

The GNOME Shell extension is different: it is actual desktop-environment integration data installed under `share/gnome-shell/extensions/...`. It has its own enablement lifecycle and belongs in a separate package for NixOS/Home Manager users.

Hyprland currently needs no equivalent package. The backend only shells out to `hyprctl` when the user is already in a Hyprland session. Bundling or depending on Hyprland would be inappropriate for GNOME and other desktop users.

## Result

- Keep `codex-computer-use-plugin` as the portable plugin/backend package.
- Keep `codex-computer-use-gnome-extension` as a separate optional GNOME integration package.
- Do not add `gnome-shell` or `hyprland` as required runtime dependencies of the plugin.
- Revisit only if we later ship Hyprland-specific integration files, services, or declarative config.
