# Codex Desktop Linux Nix Packaging Plan

## Purpose

This repository packages Codex Desktop for Linux with a small, idiomatic Nix flake.

The repository has two top-level source areas:

- `linux-packaging/`: files that adapt the official Codex Desktop app artifact for Linux and Nix.
- `computer-use/`: optional Linux Computer Use plugin packaging and GNOME Shell extension packaging.

The root flake is the integration point. It wires these inputs into package outputs. It should not contain large patch scripts, generated app trees, updater logic, or a fork/submodule of `openai/codex`.

## Upstream Artifact Boundary

This repo should package Codex Desktop from the official desktop app artifact, not from the `openai/codex` repository.

I inspected `openai/codex` at `rust-v0.128.0` and found:

- The repo contains the open-source Codex CLI, Rust app-server, protocol crates, SDKs, and CLI support for `codex app`.
- The repo does not contain the Electron desktop shell/webview source or a build target that emits Codex Desktop.
- `codex app` is installer/open logic. On macOS it downloads `Codex.dmg`; on Windows it opens the Microsoft Store installer path.
- Building the CLI/app-server from `openai/codex` is possible, but it does not build Codex Desktop.

Therefore this packaging repo should not carry `openai/codex` as a submodule. The upstream input for `codex-desktop` is the official desktop artifact, currently the macOS DMG.

## Package Contract

The root flake should expose these packages:

- `packages.${system}.default`: alias for `codex-desktop`.
- `packages.${system}.codex-desktop`: baseline Codex Desktop for Linux.
- `packages.${system}.codex-computer-use-plugin`: assembled Codex plugin directory; it builds the Rust MCP backend and packages it with plugin metadata, `.mcp.json`, and assets.
- `packages.${system}.codex-computer-use-gnome-extension`: GNOME Shell extension files for declarative installation.
- `packages.${system}.codex-desktop-with-computer-use`: composed package that depends on `codex-desktop`, `codex-computer-use-plugin`, and `codex-computer-use-gnome-extension`.

The only intended difference between `codex-desktop` and `codex-desktop-with-computer-use` is that the latter includes the Computer Use plugin payload. The GNOME extension is a separate package dependency of the variant so users can install or expose it declaratively, but it is not copied into the Electron app bundle.

Conceptually:

```nix
codex-desktop = callPackage ./linux-packaging/desktop.nix {
  nativeNodeModules = self.packages.${system}.codex-desktop-native-node-modules;
};

codex-desktop-with-computer-use = callPackage ./linux-packaging/desktop-with-computer-use.nix {
  codexDesktop = self.packages.${system}.codex-desktop;
  computerUsePlugin = self.packages.${system}.codex-computer-use-plugin;
  computerUseGnomeExtension = self.packages.${system}.codex-computer-use-gnome-extension;
};
```

This is a package dependency inside one flake. Computer Use is separate by derivation and source folder, not by flake boundary.

## Design Goals

- Keep Codex Desktop Linux adaptation in `linux-packaging/`.
- Keep Computer Use as a sibling component that can be injected into a desktop variant.
- Build with `nix build`; do not rely on `nix run` to generate mutable local output.
- Make the final desktop package a normal derivation with `$out/bin/codex-desktop`, icon, desktop entry, and patched runtime.
- Use fixed-output derivations for network-fetched binary inputs such as the official Codex Desktop DMG and Linux Electron archive.
- Make release updates mechanical: refresh artifact hashes, refresh patches, build, and record results.

## Non-Goals

- No `openai/codex` submodule or fork unless OpenAI later publishes the desktop app source there.
- No auto-update manager, background service, rollback daemon, polkit flow, or updater state machine.
- No `.deb`, `.rpm`, or pacman packaging.
- No distro auto-detection or imperative installer.
- No generated application tree checked into Git.
- No baseline dependency on Computer Use.
- No `nix run` workflow whose main job is to write the package output into the repository.

## Source Material Studied

Reference project:

- Repository: `https://github.com/ilysenko/codex-desktop-linux.git`
- Commit: `0882a62cc326707d3d288d6b62146519117579e8`

Reusable concepts:

- Download and extract the official macOS `Codex.dmg`.
- Extract `app.asar`, remove macOS-only native pieces, apply Linux-specific app patches, and repack.
- Rebuild native Node modules such as `better-sqlite3` and `node-pty` against the detected Electron version.
- Replace the macOS Electron runtime with the Linux Electron runtime for the same version.
- Install webview assets where the Linux launcher expects them.
- Generate a Linux launcher with XDG paths, Wayland/X11 handling, single-instance behavior, and CLI discovery.
- Patch Electron and native libraries for NixOS with `patchelf`, RPATH, and explicit wrapper environments.
- Install a desktop file and icon.

Excluded from this design:

- `updater/`
- `codex-update-manager`
- systemd user services
- maintainer scripts
- native distro package scripts
- local rebuild/install Make targets
- rollback state and package-retention logic

## Repository Layout

```text
.
├── flake.nix
├── flake.lock
├── PLAN.md
├── linux-packaging/               # Codex Desktop Linux/Nix adaptation only
│   ├── docs/
│   │   └── RELEASE_PATCHSET.md
│   ├── patches/
│   │   └── MANIFEST.md
│   ├── assets/
│   └── scripts/
└── computer-use/                  # Optional Computer Use plugin and GNOME extension
    └── README.md
```

## Desktop Derivation Shape

The desktop package should be built in two stages:

1. `codex-desktop-payload`: fixed-output derivation that fetches the official DMG, extracts the app, patches ASAR/webview contents, rebuilds native modules, replaces Electron, and emits a staged app tree.
2. `codex-desktop`: final baseline derivation that copies the staged tree, removes any upstream Computer Use marketplace entry, installs desktop integration, and wraps `$out/bin/codex-desktop`.

The Computer Use variant should be composed as a third stage:

- `codex-desktop-with-computer-use`: copy the baseline desktop output, inject `codex-computer-use-plugin` into `resources/plugins/openai-bundled/plugins/computer-use`, add the marketplace entry, and recreate the launcher wrapper so `CODEX_DESKTOP_APP_ROOT` points at the composed output.

The ASAR patches that make the upstream desktop app recognize Computer Use on Linux belong in `linux-packaging/`, because they modify the desktop app. The Rust backend source, plugin manifest, MCP metadata, assets, and GNOME extension source belong in `computer-use/`.

## Patchset Strategy

Patches are release artifacts, not incidental shell edits.

- `linux-packaging/patches/MANIFEST.md` records every patch, target, required/optional status, provenance, and validation.
- Version-specific patches live under `linux-packaging/patches/<desktop-version-or-artifact-hash>/`.
- Stable helper scripts live under `linux-packaging/scripts/`.
- Desktop assets copied or adapted from the reference project live under `linux-packaging/assets/` with provenance documented.
- Patches are applied to temporary extracted app content.
- Required patches must fail the build if anchors are missing.
- Optional patches may skip, but must report why they skipped.

## Release Update Workflow

For each new Codex Desktop release:

1. Identify the current official desktop artifact URL and expected hash.
2. Update artifact metadata in the flake.
3. Update release metadata in `linux-packaging/docs/RELEASE_PATCHSET.md` and `linux-packaging/patches/MANIFEST.md`.
4. Extract a temporary app tree from the artifact.
5. Apply the current patchset and record pass/fail/changed status for each patch.
6. Refresh version-specific patches under `linux-packaging/patches/<desktop-version-or-artifact-hash>/`.
7. Build `nix build .#codex-desktop`.
8. Build `nix build .#codex-computer-use-plugin`.
9. Build `nix build .#codex-computer-use-gnome-extension`.
10. Build `nix build .#codex-desktop-with-computer-use`.
11. Record known risks and manual observations in `linux-packaging/docs/RELEASE_PATCHSET.md`.

## Execution Plan

1. Create root `flake.nix` with package outputs and dev shell.
2. Implement `codex-computer-use-plugin` and `codex-computer-use-gnome-extension`.
3. Port the minimal desktop extraction, ASAR patching, Electron replacement, launcher, desktop entry, and Nix `patchelf` logic.
4. Split borrowed patch logic into documented patch units under `linux-packaging/patches/` and reusable helpers under `linux-packaging/scripts/`.
5. Add a patch report that fails required patches and reports optional patches.
6. Implement `codex-desktop-payload`.
7. Implement final baseline `codex-desktop`.
8. Implement `codex-desktop-with-computer-use` as a composition derivation.
9. Validate with `nix flake check`, `nix build .#codex-desktop`, and `nix build .#codex-desktop-with-computer-use`.

## Open Questions

- Whether OpenAI provides versioned Codex Desktop DMG URLs, or whether the flake must keep using `https://persistent.oaistatic.com/codex-app-prod/Codex.dmg`.
- Whether the desktop package should include or depend on a Linux build of the Codex CLI, or discover an existing CLI at runtime.
- Whether Computer Use source should be vendored in this repository or later sourced from a dedicated upstream repository.
- Which smoke tests can be automated without a full graphical session.
