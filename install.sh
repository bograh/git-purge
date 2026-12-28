#!/bin/sh
# Install git-purge from GitHub releases (Linux and macOS).
#
#   curl -fsSL https://raw.githubusercontent.com/bograh/git-purge/main/install.sh | sh
#
# Environment:
#   GIT_PURGE_VERSION      release tag to install, e.g. v0.2.0 (default: latest)
#   GIT_PURGE_INSTALL_DIR  where to put the binary (default: ~/.local/bin)
set -eu

REPO="bograh/git-purge"
BIN="git-purge"
VERSION="${GIT_PURGE_VERSION:-latest}"
INSTALL_DIR="${GIT_PURGE_INSTALL_DIR:-$HOME/.local/bin}"

say() { printf '%s\n' "$*" >&2; }
die() { say "error: $*"; exit 1; }

need() { command -v "$1" >/dev/null 2>&1 || die "'$1' is required but not installed"; }

download() {
	if command -v curl >/dev/null 2>&1; then
		curl -fsSL --proto '=https' --tlsv1.2 -o "$2" "$1"
	elif command -v wget >/dev/null 2>&1; then
		wget -q -O "$2" "$1"
	else
		die "curl or wget is required"
	fi
}

os=$(uname -s | tr '[:upper:]' '[:lower:]')
case "$os" in
	linux | darwin) ;;
	*) die "unsupported OS '$os' (on Windows, use install.ps1)" ;;
esac

arch=$(uname -m)
case "$arch" in
	x86_64 | amd64) arch=amd64 ;;
	aarch64 | arm64) arch=arm64 ;;
	*) die "unsupported architecture '$arch'" ;;
esac

need tar
need uname

if [ "$VERSION" = "latest" ]; then
	base="https://github.com/$REPO/releases/latest/download"
else
	case "$VERSION" in v*) ;; *) VERSION="v$VERSION" ;; esac
	base="https://github.com/$REPO/releases/download/$VERSION"
fi

archive="${BIN}_${os}_${arch}.tar.gz"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

say "Downloading $archive ($VERSION)..."
download "$base/$archive" "$tmp/$archive" || die "download failed: $base/$archive"
download "$base/checksums.txt" "$tmp/checksums.txt" || die "download failed: $base/checksums.txt"

expected=$(awk -v f="$archive" '$2 == f { print $1 }' "$tmp/checksums.txt")
[ -n "$expected" ] || die "no checksum listed for $archive"
if command -v sha256sum >/dev/null 2>&1; then
	actual=$(sha256sum "$tmp/$archive" | awk '{ print $1 }')
elif command -v shasum >/dev/null 2>&1; then
	actual=$(shasum -a 256 "$tmp/$archive" | awk '{ print $1 }')
else
	die "sha256sum or shasum is required to verify the download"
fi
[ "$expected" = "$actual" ] || die "checksum mismatch for $archive"

tar -xzf "$tmp/$archive" -C "$tmp" "$BIN"
mkdir -p "$INSTALL_DIR"
install -m 0755 "$tmp/$BIN" "$INSTALL_DIR/$BIN" 2>/dev/null \
	|| { cp "$tmp/$BIN" "$INSTALL_DIR/$BIN" && chmod 0755 "$INSTALL_DIR/$BIN"; }

say "Installed $("$INSTALL_DIR/$BIN" version) to $INSTALL_DIR/$BIN"

case ":$PATH:" in
	*":$INSTALL_DIR:"*) say "Run it with: git purge" ;;
	*)
		say ""
		say "$INSTALL_DIR is not on your PATH. Add this to your shell profile:"
		say "  export PATH=\"$INSTALL_DIR:\$PATH\""
		;;
esac
