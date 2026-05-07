# Codex for NixOS

This repository provides a Nix package for Codex on Linux and NixOS.

Codex is OpenAI's coding agent for working on software projects with AI. The desktop app gives you a local workspace for creating projects, running agent threads, reviewing changes, and moving between the app, the CLI, and your editor.

OpenAI currently publishes the Codex app for macOS and Windows. This package starts from the official app download and applies the Linux/NixOS fixes needed to run it as a normal desktop app.

This is an unofficial Linux/NixOS package. It is not an official OpenAI Linux release, it is not the upstream `openai/codex` CLI source tree, and it does not build the app from upstream source.

## Acknowledgements

This project owes a substantial debt to Ilya Lysenko's `codex-desktop-linux` project:

https://github.com/ilysenko/codex-desktop-linux

Much of the Linux packaging approach and app patching strategy here came from or was inspired by that work. The Computer Use functionality also includes code vendored from `codex-desktop-linux` and adapted for this repository's NixOS-focused flake workflow.

Thank you to Ilya Lysenko and the contributors to `codex-desktop-linux` for doing the hard work of making Codex Desktop usable on Linux in the first place.

## Install

With Nix already installed:

```sh
nix profile install --extra-experimental-features 'nix-command flakes' github:ToxicPine/codex-nixos#codex-desktop-with-computer-use
```

Then start it from your app launcher, or run:

```sh
codex-desktop
```

To install the baseline desktop app without the optional Computer Use plugin:

```sh
nix profile install --extra-experimental-features 'nix-command flakes' github:ToxicPine/codex-nixos#codex-desktop
```

If you do not have Nix installed, the included installer can bootstrap Determinate Nix and then install the package:

```sh
curl -L https://raw.githubusercontent.com/ToxicPine/codex-nixos/master/install.sh -o install.sh
sh install.sh
```

Use `sh install.sh --no-computer-use` for the baseline app.

## Use On NixOS

Add this flake as an input:

```nix
{
  inputs.codex-nixos.url = "github:ToxicPine/codex-nixos";
}
```

Then add one package to your system packages:

```nix
{ inputs, pkgs, ... }:

{
  environment.systemPackages = [
    inputs.codex-nixos.packages.${pkgs.system}.codex-desktop-with-computer-use
  ];
}
```

For the baseline app, use:

```nix
inputs.codex-nixos.packages.${pkgs.system}.codex-desktop
```

## Package Choices

- `codex-desktop`: Codex patched to run on Linux/NixOS.
- `codex-desktop-with-computer-use`: Codex plus the bundled Computer Use plugin payload.
- `codex-computer-use-plugin`: the Computer Use plugin package by itself.
- `codex-computer-use-gnome-extension`: optional GNOME Shell extension files for Computer Use window control.

Most users should choose `codex-desktop-with-computer-use`. Choose `codex-desktop` if you only want the desktop app and do not want the Computer Use plugin included.

## Computer Use Notes

The Computer Use variant includes the plugin that lets Codex talk to a Linux backend for desktop interaction. Some desktop-control features still depend on your session setup, not just the package.

Depending on your desktop environment, you may need:

- accessibility support enabled
- a working XDG Desktop Portal
- `ydotoold` with `/dev/uinput` access for fallback input control
- the GNOME Shell extension installed and enabled for GNOME window listing and focus support

The GNOME extension is packaged separately so NixOS and Home Manager users can install or enable it declaratively.

## Build Locally

From this repository:

```sh
nix build .#codex-desktop
nix build .#codex-desktop-with-computer-use
```

Run the built app:

```sh
./result/bin/codex-desktop
```

## How This Works

The package starts from the official Codex app download, extracts the app, swaps in the Linux Electron runtime, applies the Linux patches needed by the desktop app, rebuilds the native pieces, and wraps the result for NixOS.

The packaging logic lives in `linux-packaging/`. The optional Computer Use plugin and GNOME extension live in `computer-use/`.

See `PLAN.md` for the design and maintenance plan.

## Upstream Links

- Codex Desktop for Linux inspiration: https://github.com/ilysenko/codex-desktop-linux
- Codex product page: https://openai.com/codex/
- Introducing the Codex app: https://openai.com/index/introducing-the-codex-app/
- Codex getting started guide: https://openai.com/academy/codex-how-to-start/
- Codex CLI source: https://github.com/openai/codex
