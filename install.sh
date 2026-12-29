#!/usr/bin/env bash
set -euo pipefail

# Instalador Linux/macOS (WSL/Git Bash también) para script-de-creacion-de-maquinas-virtuales-marca-acme
PREFIX="${PREFIX:-/usr/local}"
BINDIR="$PREFIX/bin"
SHAREDIR="$PREFIX/share/acme-vm-creator"
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
  SUDO="sudo"
else
  SUDO=""
fi

echo "[*] Instalando ACME VM Creator en $PREFIX ..."
$SUDO mkdir -p "$BINDIR" "$SHAREDIR/scripts" "$SHAREDIR/dotnet" "$SHAREDIR/docs"
$SUDO install -m 0755 "$SRC_DIR/create_vm.sh" "$BINDIR/acme-vm-creator"
$SUDO install -m 0755 "$SRC_DIR/create_vm.sh" "$SHAREDIR/create_vm.sh"
$SUDO cp -r "$SRC_DIR/scripts/." "$SHAREDIR/scripts/" 2>/dev/null || true
$SUDO cp -r "$SRC_DIR/dotnet/." "$SHAREDIR/dotnet/" 2>/dev/null || true
$SUDO cp -r "$SRC_DIR"/*.md "$SHAREDIR/docs/" 2>/dev/null || true

echo "[ok] Instalado."
echo "     Comando: acme-vm-creator --help"
echo "     Fuente:  $SHAREDIR"
