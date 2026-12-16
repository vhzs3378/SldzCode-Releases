#!/usr/bin/env bash
set -euo pipefail

echo "=============================================="
echo "  Sldz Code — Instalador Linux / CachyOS"
echo "=============================================="

sudo pacman -S --needed --noconfirm curl tar imagemagick 2>/dev/null || true

# Seed optimal Sldz Code WARP config
CFG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/rune-opencode"
mkdir -p "$CFG_DIR/infinite"
if [ ! -f "$CFG_DIR/infinite.json" ]; then
  cat > "$CFG_DIR/infinite.json" <<'EOF'
{"mode":"WARP","proxy":null,"socksCurrent":null,"custom":null,"auto":true,"country":"","fast":true,"attempts":15,"rotateUrl":"","vpnLocations":"","socks":"","burned":[],"burnedAt":0.0,"warpEngine":"auto","autoRoute":true,"urnProxy":"","urnClient":"","warpStable":true,"failClosed":false,"chainProxiesViaWarp":false,"rotateForever":false,"autoResumeGoal":false}
EOF
fi

URL="https://github.com/vhzs3378/SldzCode-Releases/releases/latest/download/sldz-code-cli-linux-x64-2.66.2.tar.gz"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "Baixando Sldz Code Linux x64..."
curl -fL "$URL" -o "$TMP/sldz-cli.tar.gz"
tar -xzf "$TMP/sldz-cli.tar.gz" -C "$TMP"
sudo install -Dm755 "$TMP/opencode" /usr/local/bin/sldz-code
echo ""
echo "Sldz Code instalado! Execute: sldz-code"