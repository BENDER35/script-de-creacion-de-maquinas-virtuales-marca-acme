#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${1:-2.0.0}"
PKGNAME="acme-vm-creator"
BUILD="$ROOT/build/deb/${PKGNAME}_${VERSION}_all"
rm -rf "$BUILD"
mkdir -p "$BUILD/DEBIAN" "$BUILD/usr/bin" "$BUILD/usr/share/$PKGNAME/scripts" "$BUILD/usr/share/$PKGNAME/dotnet" "$BUILD/usr/share/doc/$PKGNAME"
cat > "$BUILD/DEBIAN/control" <<EOF
Package: $PKGNAME
Version: $VERSION
Section: utils
Priority: optional
Architecture: all
Maintainer: BENDER35 <noreply@example.com>
Depends: bash, debootstrap, qemu-utils, parted, e2fsprogs, curl, jq
Recommends: virtualbox, qemu-system-x86, zip, p7zip-full
Description: ACME VM Creator - crea máquinas virtuales Debian/Ubuntu/Kali/Parrot/MX/Mint/LMDE
 Script automatizado para generar imágenes de VM con debootstrap/chroot para múltiples
 hipervisores. Incluye catálogo de releases soportadas y antiguas (EOL, bajo demanda).
EOF
install -m 0755 "$ROOT/create_vm.sh" "$BUILD/usr/bin/acme-vm-creator"
cp -r "$ROOT/scripts/." "$BUILD/usr/share/$PKGNAME/scripts/" 2>/dev/null || true
cp -r "$ROOT/dotnet/." "$BUILD/usr/share/$PKGNAME/dotnet/" 2>/dev/null || true
cp "$ROOT"/README*.md "$ROOT"/HISTORIAL_CAMBIOS*.md "$ROOT"/DOCUMENTACION_TECNICA*.md "$ROOT"/GUIA_DIDACTICA*.md "$ROOT/ACERCA DE.md" "$BUILD/usr/share/doc/$PKGNAME/" 2>/dev/null || true
mkdir -p "$ROOT/dist"
dpkg-deb --build --root-owner-group "$BUILD" "$ROOT/dist/${PKGNAME}_${VERSION}_all.deb"
echo "[ok] $ROOT/dist/${PKGNAME}_${VERSION}_all.deb"
