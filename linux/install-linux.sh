#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${SLDZ_REPO_URL:-https://github.com/vhzs3378/SldzCode.git}"
RELEASES_REPO="${SLDZ_RELEASES_REPO:-vhzs3378/SldzCode-Releases}"
FEED_URL="${SLDZ_UPDATE_FEED:-https://raw.githubusercontent.com/vhzs3378/SldzCode-Releases/main/release}"
RELEASE_API="https://api.github.com/repos/${RELEASES_REPO}/releases/latest"
BUILD_ROOT="${SLDZ_BUILD_DIR:-$HOME/.cache/sldz-code-src}"

# User-owned install folder (in-place updates from the release feed) and shortcuts.
INSTALL_DIR="${SLDZ_INSTALL_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/sldz-code}"
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
ICON_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor"

echo "=============================================="
echo "  Sldz Code — Instalador CachyOS / Arch Linux"
echo "=============================================="

# 1. Dependências do sistema
echo "[1/5] Instalando dependências base via pacman..."
sudo pacman -S --needed --noconfirm \
  base-devel curl git pkgconf clang lld rustup imagemagick \
  gtk3 libxkbcommon vulkan-icd-loader wayland libxcb openssl tar \
  wireguard-tools tor

if command -v rustup >/dev/null 2>&1; then
  rustup default stable >/dev/null 2>&1 || true
fi

# 2. Bun
if ! command -v bun >/dev/null 2>&1; then
  echo "[2/5] Instalando Bun..."
  curl -fsSL https://bun.sh/install | bash
  export PATH="$HOME/.bun/bin:$PATH"
fi

# 3. Cloudflare WARP + WireGuard
if ! command -v warp-cli >/dev/null 2>&1; then
  echo "[3/5] Instalando Cloudflare WARP (via paru/yay)..."
  if command -v paru >/dev/null 2>&1; then
    paru -S --needed --noconfirm cloudflare-warp-bin || true
  elif command -v yay >/dev/null 2>&1; then
    yay -S --needed --noconfirm cloudflare-warp-bin || true
  else
    echo "  Aviso: paru/yay não encontrado — usando wireproxy integrado."
  fi
fi

if command -v warp-cli >/dev/null 2>&1; then
  echo "[4/5] Configurando Cloudflare WARP em modo WireGuard..."
  sudo systemctl enable --now warp-svc.service || true
  sleep 2
  warp-cli --accept-tos registration new >/dev/null 2>&1 || true
  warp-cli --accept-tos tunnel protocol set WireGuard || true
  warp-cli --accept-tos connect || true
fi

# Seed optimal Sldz Code WARP + Look defaults
CFG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/rune-opencode"
mkdir -p "$CFG_DIR/infinite"
if [ ! -f "$CFG_DIR/infinite.json" ]; then
  cat > "$CFG_DIR/infinite.json" <<'EOF'
{"mode":"WARP","proxy":null,"socksCurrent":null,"custom":null,"auto":true,"country":"","fast":true,"attempts":15,"rotateUrl":"","vpnLocations":"","socks":"","burned":[],"burnedAt":0.0,"warpEngine":"auto","autoRoute":true,"urnProxy":"","urnClient":"","warpStable":true,"failClosed":false,"chainProxiesViaWarp":false,"rotateForever":false,"autoResumeGoal":false}
EOF
fi
if [ ! -f "$CFG_DIR/infinite/infinite-look.json" ]; then
  cat > "$CFG_DIR/infinite/infinite-look.json" <<'EOF'
{"bgPath":"/opt/sldz-code/resources/wallpapers/sldz-default.png","bgOpacity":34,"bgBlur":1,"accentColor":"#dc2626","composerColor":"#0b0b0e","composerOpacity":88,"composerBorder":"#dc2626","recoveryColor":"#1a0a0c"}
EOF
fi

write_shortcuts() {
  mkdir -p "$BIN_DIR" "$APP_DIR" "$ICON_DIR/512x512/apps" "$ICON_DIR/128x128/apps"
  cat > "$BIN_DIR/sldz-code" <<EOF
#!/usr/bin/env bash
exec "${INSTALL_DIR}/opencode-desktop" "\$@"
EOF
  chmod 755 "$BIN_DIR/sldz-code"

  local icon="sldz-code"
  if [ -f "$INSTALL_DIR/icon.png" ]; then
    install -Dm644 "$INSTALL_DIR/icon.png" "$ICON_DIR/512x512/apps/sldz-code.png"
  elif [ -f "$INSTALL_DIR/icon-512.png" ]; then
    install -Dm644 "$INSTALL_DIR/icon-512.png" "$ICON_DIR/512x512/apps/sldz-code.png"
  elif [ -f "$INSTALL_DIR/resources/icon.png" ]; then
    install -Dm644 "$INSTALL_DIR/resources/icon.png" "$ICON_DIR/512x512/apps/sldz-code.png"
  else
    icon="utilities-terminal"
  fi
  if [ -f "$INSTALL_DIR/128x128.png" ]; then
    install -Dm644 "$INSTALL_DIR/128x128.png" "$ICON_DIR/128x128/apps/sldz-code.png"
  fi

  cat > "$APP_DIR/sldz-code.desktop" <<EOF
[Desktop Entry]
Name=Sldz Code
GenericName=AI Coding & Chat Studio
Comment=Sldz Code — AI coding, Chat com criação/edição de imagens, Fila de Mensagens e Cloudflare WARP WireGuard
Exec=${INSTALL_DIR}/opencode-desktop %U
Icon=${icon}
Terminal=false
Type=Application
Categories=Development;IDE;Utility;
Keywords=AI;Code;Chat;Sldz;WARP;
StartupWMClass=Sldz Code
MimeType=x-scheme-handler/opencode-rune;
EOF
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
  command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$ICON_DIR" >/dev/null 2>&1 || true
}

ensure_wireproxy() {
  local target="$INSTALL_DIR/resources/bin/wireproxy-linux-x64"
  if [ -x "$target" ] || command -v wireproxy >/dev/null 2>&1; then
    echo "  [ok] wireproxy (WARP embutido)"
    return 0
  fi
  echo "  [..] wireproxy ausente — baixando WARP embutido..."
  mkdir -p "$(dirname "$target")"
  local tmp; tmp="$(mktemp -d)"
  if curl -fsSL "https://github.com/whyvl/wireproxy/releases/download/v1.0.9/wireproxy_linux_amd64.tar.gz" | tar -xz -C "$tmp" 2>/dev/null && [ -f "$tmp/wireproxy" ]; then
    install -m755 "$tmp/wireproxy" "$target"
    echo "  [ok] wireproxy instalado em $target"
  else
    echo "  [!!] falha ao baixar wireproxy; o modo WARP embutido pode ficar indisponível"
  fi
  rm -rf "$tmp"
}

install_from_archive() {
  local archive="$1" version="$2"
  local stage="$INSTALL_DIR.staged-$$"
  local old="$INSTALL_DIR.old-$$"
  rm -rf "$stage"
  mkdir -p "$stage"
  tar --no-same-owner -xf "$archive" -C "$stage"
  if [ ! -f "$stage/opencode-desktop" ]; then
    echo "  Erro: o pacote baixado não contém opencode-desktop." >&2
    rm -rf "$stage"
    return 1
  fi
  chmod 755 "$stage/opencode-desktop"
  # Mark the folder as updater-managed; the in-app updater preserves this marker on swap.
  if [ ! -f "$stage/.sldz-code-install" ]; then
    printf '%s\n' "${version:-unknown}" > "$stage/.sldz-code-install"
  fi
  # Keep the feed override beside the executable so the app always reads the public feed.
  printf '%s\n' "$FEED_URL" > "$stage/sldz-update-feed.txt"
  mkdir -p "$(dirname "$INSTALL_DIR")"
  if [ -e "$INSTALL_DIR" ]; then
    rm -rf "$old"
    mv "$INSTALL_DIR" "$old"
    if ! mv "$stage" "$INSTALL_DIR"; then
      mv "$old" "$INSTALL_DIR" || true
      rm -rf "$stage"
      return 1
    fi
    rm -rf "$old"
  else
    mv "$stage" "$INSTALL_DIR"
  fi
  # Bundled desktop entry / extra assets, if the tarball carries them.
  install -Dm644 "$INSTALL_DIR/sldz-code.desktop" "$APP_DIR/sldz-code.desktop" 2>/dev/null || true
  write_shortcuts
  ensure_wireproxy
}

# 5. Tenta baixar binário pré-compilado do GitHub Releases (rápido) ou compila nativo otimizado pro CachyOS
PREBUILT_URL=""
PREBUILT_SHA256=""
PREBUILT_VERSION=""
MANIFEST_URL="${FEED_URL%/}/opencode/desktop-rune/latest.json"

if [ "${SLDZ_FORCE_BUILD:-0}" != "1" ]; then
  TMP_MANIFEST="$(mktemp)"
  if curl -fsSL "$MANIFEST_URL" -o "$TMP_MANIFEST" 2>/dev/null; then
    if command -v python3 >/dev/null 2>&1; then
      eval "$(python3 - "$TMP_MANIFEST" <<'PY'
import json, shlex, sys
try:
    m = json.load(open(sys.argv[1], encoding="utf-8"))
    rel = m.get("release") or {}
    t = (rel.get("targets") or {}).get("linux-x64-tar.gz") or {}
    url = t.get("url") or ""
    sha = t.get("sha256") or ""
    ver = rel.get("version") or ""
    print(f"PREBUILT_URL={shlex.quote(url)}")
    print(f"PREBUILT_SHA256={shlex.quote(sha)}")
    print(f"PREBUILT_VERSION={shlex.quote(ver)}")
except Exception:
    pass
PY
)"
    fi
    if [ -z "$PREBUILT_URL" ]; then
      PREBUILT_URL="$(grep -oE '"url"[[:space:]]*:[[:space:]]*"[^"]*sldz-code-linux-x64[^"]*\.tar\.gz"' "$TMP_MANIFEST" | head -n1 | sed -E 's/^"url"[[:space:]]*:[[:space:]]*"([^"]*)"$/\1/' || true)"
    fi
  fi
  rm -f "$TMP_MANIFEST"

  # Fallback: public GitHub Releases API (asset sldz-code-linux-x64-<ver>.tar.gz).
  if [ -z "$PREBUILT_URL" ]; then
    PREBUILT_URL="$(curl -fsSL "$RELEASE_API" 2>/dev/null | grep -oE 'https://github.com/[^"]+/releases/download/[^"]+/sldz-code-linux-x64[^"]*\.tar\.gz' | head -n1 || true)"
  fi
fi

if [ -n "$PREBUILT_URL" ]; then
  echo "[5/5] Baixando build pré-compilada Linux de $PREBUILT_URL..."
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  curl -fL "$PREBUILT_URL" -o "$TMP_DIR/sldz-linux.tar.gz"
  if [ -n "$PREBUILT_SHA256" ] && command -v sha256sum >/dev/null 2>&1; then
    got="$(sha256sum "$TMP_DIR/sldz-linux.tar.gz" | awk '{print $1}')"
    if [ "$(printf '%s' "$got" | tr 'A-F' 'a-f')" != "$(printf '%s' "$PREBUILT_SHA256" | tr 'A-F' 'a-f')" ]; then
      echo "  Erro: SHA-256 do pacote não confere (esperado $PREBUILT_SHA256, obtido $got)." >&2
      exit 1
    fi
  fi
  install_from_archive "$TMP_DIR/sldz-linux.tar.gz" "$PREBUILT_VERSION"
  echo "  Instalado em $INSTALL_DIR (atualização in-place ativa)."
else
  # Resolve local repo or clone from GitHub when piped via curl | bash
  SCRIPT_PATH="${BASH_SOURCE[0]:-}"
  if [ -n "$SCRIPT_PATH" ] && [ -f "$SCRIPT_PATH" ] && [ -d "$(cd "$(dirname "$SCRIPT_PATH")/.." && pwd)/opencode-app" ]; then
    REPO_DIR="$(cd "$(dirname "$SCRIPT_PATH")/.." && pwd)"
  else
    echo "[5/5] Clonando Sldz Code do GitHub para compilar nativo no CachyOS..."
    if [ -d "$BUILD_ROOT/.git" ]; then
      git -C "$BUILD_ROOT" pull --ff-only || true
    else
      rm -rf "$BUILD_ROOT"
      git clone --depth 1 "$REPO_URL" "$BUILD_ROOT"
    fi
    REPO_DIR="$BUILD_ROOT"
  fi
  echo "[5/5] Compilando e instalando pacote Sldz Code (-C target-cpu=native)..."
  cd "$REPO_DIR/cachyos"
  makepkg -si --noconfirm
  echo "  Pacote instalado em /opt/sldz-code (atualizações via página da release)."
fi

echo ""
echo "=============================================="
echo "  Sldz Code instalado com sucesso no CachyOS!"
echo "  Execute: sldz-code (ou pelo menu de apps)"
if [ -d "$INSTALL_DIR" ]; then
  echo "  Instalação do usuário: $INSTALL_DIR"
fi
echo "  Feed de atualizações: $FEED_URL"
echo "=============================================="
