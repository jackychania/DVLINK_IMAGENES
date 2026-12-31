#!/bin/bash
# Fabrica la imagen de Banana Pi M2 Zero y la comprueba. Va en DVLINK_IMAGENES.
#   sudo bash otras-placas/publicar/fabricar.sh CARPETA_SALIDA [base.img.xz]
# La base es una versión concreta de Armbian, la que se ha probado: no se coge la
# última. Para cambiarla, otra dirección y otra suma, y probarla antes.
# Necesita fdisk, dosfstools, mtools, qemu-user-static (si no es ARM) e internet.
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
BASE_URL=https://github.com/armbian/community/releases/download/26.11.0-trunk.181/Armbian_community_26.11.0-trunk.181_Bananapim2zero_trixie_current_6.18.71_minimal.img.xz
BASE_SUMA=7da95ba968caa76fda89ca08ab064985965efb43e351594dcfcac08e1dde6e3d
mkdir -p "${1:?carpeta de salida}"; OUT="$(cd "$1" && pwd)"; BASE="${2:-}"
IMG="$OUT/dvlink-banana-pi-m2-zero.img"
M="$(mktemp -d)"; trap 'umount "$M" 2>/dev/null || true; rmdir "$M" 2>/dev/null || true' EXIT
if [ -z "$BASE" ]; then
	BASE="$OUT/base.img.xz"
	curl -fsSL --retry 3 -o "$BASE" "$BASE_URL"
fi
echo "$BASE_SUMA  $BASE" | sha256sum --strict -c -

PORTAL=1 bash "$AQUI/../imagen/hacer-imagen.sh" "$BASE" sinovoip,bpi-m2-zero "Banana Pi M2 Zero" dvlink-banana "$IMG"

# Lo que no puede faltar ni sobrar, mirado en la imagen ya cerrada.
mal() { echo "MAL: $*" >&2; exit 1; }
INICIO="$(sfdisk -d "$IMG" | sed -n 's/.*start= *\([0-9]*\).*/\1/p' | head -1)"
FAT="$(sfdisk -d "$IMG" | sed -n 's/.*start= *\([0-9]*\).*/\1/p' | tail -1)"
mount -o "ro,loop,noload,offset=$((INICIO * 512))" "$IMG" "$M"
VERSION="$(cat "$M/opt/dvlink/dvlink/actual/VERSION")"
[ -n "$VERSION" ] || mal "sin DvLink"
[ -x "$M/opt/dvlink/programas/MMDVM-Host" ] || mal "sin los programas de radio"
grep -q '^overlays=.*uart3.*i2c0' "$M/boot/armbianEnv.txt" || mal "los pines no se encienden"
[ -x "$M/usr/local/sbin/dvlink-estreno" ] || mal "sin wifi.txt"
[ -e "$M/etc/dvlink/pide_acceso" ] || mal "no pediría usuario y contraseña"
grep -q '^root:\*:' "$M/etc/shadow" || mal "root tiene contraseña"
! ls "$M"/etc/ssh/ssh_host_* >/dev/null 2>&1 || mal "lleva claves de SSH, iguales para todos"
[ ! -s "$M/etc/machine-id" ] || mal "lleva la identidad de este ordenador"
! find "$M/etc/systemd/system" \( -name ssh.service -o -name sshd.service -o -name ssh.socket \) -type l | grep -q . || mal "SSH encendido"
! ls "$M"/etc/NetworkManager/system-connections/* >/dev/null 2>&1 || mal "lleva una Wi-Fi guardada"
umount "$M"
[ -z "$(mcopy -n -i "$IMG@@$((FAT * 512))" ::wifi.txt - | tr -d '\r' | sed -n 's/^\(red\|clave\|ssh\)=//p' | tr -d '\n')" ] || mal "wifi.txt no está vacío"

GRANDE="$(stat -c %s "$IMG")"
xz -T0 -6 -f "$IMG"
SUMA="$(sha256sum "$IMG.xz" | cut -d' ' -f1)"
jq -n --arg v "$VERSION" --arg s "$SUMA" --argjson t "$(stat -c %s "$IMG.xz")" --argjson g "$GRANDE" \
	'{archivo: "dvlink-banana-pi-m2-zero.img.xz", version: $v, suma: $s, tamano: $t, tamano_abierta: $g}' > "$OUT/dvlink-banana-pi-m2-zero.json"
echo "BIEN: $(cat "$OUT/dvlink-banana-pi-m2-zero.json")"
