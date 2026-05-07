#!/usr/bin/env sh
set -eu
set -f

DEFAULT_NIX_INSTALLER_URL=https://install.determinate.systems/nix
FLAKE_REF=github:ToxicPine/codex-nixos
PACKAGE_WITH_COMPUTER_USE=codex-desktop-with-computer-use
PACKAGE_WITHOUT_COMPUTER_USE=codex-desktop
INSTALLED_COMMAND=codex-desktop

installer_url=${NIX_INSTALLER_URL:-$DEFAULT_NIX_INSTALLER_URL}
selected_package=$PACKAGE_WITH_COMPUTER_USE
assume_yes=${INSTALL_ASSUME_YES:-0}
tmp=

die() {
  printf '%s\n' "error: $*" >&2
  exit 1
}

info() {
  printf '%s\n' "$*" >&2
}

usage() {
  cat >&2 <<'EOF'
Usage: install.sh [options]

Install Codex from github:ToxicPine/codex-nixos via Nix.

Options:
  -y, --yes, --no-confirm  Allow non-interactive Nix bootstrap
      --no-computer-use    Install baseline Codex instead of the Computer Use variant
  -h, --help               Show this help

Environment:
  NIX_INSTALLER_URL                 Override Determinate installer URL
  INSTALL_ASSUME_YES=1              Same as --yes
EOF
}

need() {
  command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

is_tty() {
  [ -t 0 ] && [ -t 1 ]
}

can_prompt() {
  [ "${CI:-}" != 1 ] && is_tty
}

has_nix() {
  command -v nix >/dev/null 2>&1 && nix --version >/dev/null 2>&1
}

prepend_path() {
  case ":$PATH:" in
    *:"$1":*) ;;
    *) PATH=$1:$PATH ;;
  esac
}

add_nix_to_path() {
  if [ -d /nix/var/nix/profiles/default/bin ]; then
    prepend_path /nix/var/nix/profiles/default/bin
  fi
  if [ -d "$HOME/.nix-profile/bin" ]; then
    prepend_path "$HOME/.nix-profile/bin"
  fi
  return 0
}

confirm() {
  printf '%s [y/N] ' "$1" >&2
  read -r answer || return 1
  case "$answer" in
    y|Y|yes|YES) return 0 ;;
    *) return 1 ;;
  esac
}

cleanup() {
  if [ -n "$tmp" ] && [ -f "$tmp" ]; then
    rm -f "$tmp"
  fi
}

on_exit() {
  status=$?
  cleanup
  exit "$status"
}

trap on_exit EXIT
trap 'cleanup; exit 129' HUP
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    -y|--yes|--no-confirm)
      assume_yes=1
      ;;
    --no-computer-use)
      selected_package=$PACKAGE_WITHOUT_COMPUTER_USE
      ;;
    --)
      shift
      break
      ;;
    *)
      die "unknown option: $1"
      ;;
  esac
  shift
done

[ "$#" -eq 0 ] || die "unexpected positional arguments"

add_nix_to_path

if ! has_nix; then
  if [ "$assume_yes" != 1 ]; then
    if can_prompt; then
      confirm "Nix is not installed. Install Determinate Nix now?" || die "Nix is required"
    else
      die "Nix is required; rerun with --yes to install Determinate Nix non-interactively"
    fi
  fi

  need curl

  if command -v mktemp >/dev/null 2>&1; then
    tmp=$(mktemp "${TMPDIR:-/tmp}/determinate-nix-installer.XXXXXX") || die "cannot create temporary file"
  else
    tmp=${TMPDIR:-/tmp}/determinate-nix-installer.$$
    : >"$tmp" || die "cannot create temporary file: $tmp"
  fi

  info "Downloading Determinate Nix installer from $installer_url"
  curl --proto '=https' --tlsv1.2 -sSfL "$installer_url" -o "$tmp" ||
    die "failed to download Determinate Nix installer from $installer_url"

  info "Installing Determinate Nix"
  sh "$tmp" install --no-confirm ||
    die "Determinate Nix installation failed"

  add_nix_to_path
fi

has_nix || die "Nix installation completed, but nix is not available in this shell"

target=$FLAKE_REF#$selected_package
info "Installing $target"
nix profile install --extra-experimental-features 'nix-command flakes' "$target" ||
  die "failed to install $target"

command -v "$INSTALLED_COMMAND" >/dev/null 2>&1 ||
  die "installed package, but '$INSTALLED_COMMAND' is not available on PATH; start a new shell or check your Nix profile"
info "Installed $INSTALLED_COMMAND at $(command -v "$INSTALLED_COMMAND")"
