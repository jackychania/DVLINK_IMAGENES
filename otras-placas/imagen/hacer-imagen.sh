#!/bin/bash
# Imagen de PRUEBA de DvLink para una placa que no es Raspberry, a partir de la de
# Armbian «Debian Trixie minimal» de esa placa.
# Necesita fdisk, dosfstools y mtools.
#   sudo bash hacer-imagen.sh armbian.img[.xz] "sinovoip,bpi-m2-zero" "Banana Pi M2 Zero" dvlink-banana salida.img
# Con PORTAL=1 delante, la segunda imagen: lleva DvLink ya instalado y NetworkManager,
# y abre la Wi-Fi propia «DvLink 2.0». Necesita internet y, si este ordenador no es
# ARM, qemu-user-static.
# El arranque de Armbian no se toca: su partición sigue la primera y en su sitio; solo
# se amplía, y detrás se añade otra pequeña (DVLINK) que se ve en Windows.
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
ORIGEN="$1" COMPATIBLE="$2" MODELO="$3" NOMBRE="$4" SALIDA="$5"
TOTAL_MB=3584 FAT_MB=64 LEEME=LEEME.txt
W="$(mktemp -d)"; L=""
trap 'umount "$W"/r/{dev,sys,run,tmp,proc} 2>/dev/null || true; umount "$W/r" 2>/dev/null || true; [ -z "$L" ] || losetup -d $L 2>/dev/null || true; rm -rf "$W"' EXIT
case "$ORIGEN" in *.xz) xz -dc "$ORIGEN" > "$SALIDA" ;; *) cp --sparse=always "$ORIGEN" "$SALIDA" ;; esac

sfdisk -d "$SALIDA" > "$W/antes"
[ "$(grep -c 'start=' "$W/antes")" = 1 ] || { echo "Se esperaba una sola partición:"; cat "$W/antes"; exit 1; }
grep -q '^label: dos' "$W/antes" || { echo "Se esperaba una tabla MBR"; exit 1; }
INICIO="$(sed -n 's/.*start= *\([0-9]*\).*/\1/p' "$W/antes")"
FIN=$(((TOTAL_MB - FAT_MB) * 2048)); TAM=$((FIN - INICIO)); FAT=$((FAT_MB * 2048 - 2048))
truncate -s "${TOTAL_MB}M" "$SALIDA"
{ sed "s/size= *[0-9]*/size=$TAM/" "$W/antes"; echo "start=$FIN, size=$FAT, type=c"; } | grep -v '^last-lba' | sfdisk -q "$SALIDA"

A="$(losetup -f --show -o $((INICIO * 512)) --sizelimit $((TAM * 512)) "$SALIDA")"; L="$A"
B="$(losetup -f --show -o $((FIN * 512)) --sizelimit $((FAT * 512)) "$SALIDA")"; L="$A $B"
e2fsck -fy "$A" >/dev/null || [ $? = 1 ]; resize2fs "$A" >/dev/null
mkfs.vfat -F 32 -s 1 -n DVLINK "$B" >/dev/null
mkdir "$W/r" "$W/f" "$W/falso"; mount "$A" "$W/r"; R="$W/r"

# Los pines, con el mismo preparador de siempre: lee la placa de unos ficheros que
# aquí se le ponen, y no instala nada (eso, en el primer encendido).
mkdir -p "$R/proc/device-tree"
printf '%s\0allwinner,sun8i-h3\0' "$COMPATIBLE" > "$R/proc/device-tree/compatible"; printf '%s\0' "$MODELO" > "$R/proc/device-tree/model"
printf '#!/bin/sh\nexit 0\n' > "$W/falso/systemctl"; chmod 755 "$W/falso/systemctl"; echo : > "$W/nada.sh"
PATH="$W/falso:$PATH" DVLINK_RAIZ="$R" DVLINK_MAQUINA=armv7l DVLINK_INSTALADOR="$W/nada.sh" bash "$AQUI/../preparar.sh"
rm -rf "$R/proc/device-tree"

[ "${PORTAL:-0}" = 0 ] || . "$AQUI/con-portal.sh"

install -m 755 "$AQUI/dvlink-estreno" "$R/usr/local/sbin/dvlink-estreno"
install -m 644 "$AQUI/dvlink-estreno.service" "$R/etc/systemd/system/"
mkdir -p "$R/etc/systemd/system/multi-user.target.wants"
ln -sf ../dvlink-estreno.service "$R/etc/systemd/system/multi-user.target.wants/dvlink-estreno.service"
VIEJO="$(cat "$R/etc/hostname")"; echo "$NOMBRE" > "$R/etc/hostname"; sed -i "s/\b$VIEJO\b/$NOMBRE/g" "$R/etc/hosts"

# Armbian viene con root/1234, SSH abierto y entrando solo por pantalla. Aquí root
# no tiene contraseña válida y SSH está apagado hasta que se ponga una en wifi.txt.
sed -i 's/^root:[^:]*:[^:]*:/root:*:20000:/' "$R/etc/shadow"
rm -f "$R/root/.not_logged_in_yet" "$R"/etc/systemd/system/{getty@.service.d,serial-getty@.service.d}/override.conf
find "$R/etc/systemd/system" \( -name ssh.service -o -name sshd.service -o -name ssh.socket \) -type l -delete

sed 's/$/\r/' "$AQUI/wifi.txt" > "$W/f/wifi.txt"
sed 's/$/\r/' "$AQUI/$LEEME" > "$W/f/LEEME.txt"
mcopy -i "$B" "$W/f/wifi.txt" "$W/f/LEEME.txt" ::
sync; umount "$R"; e2fsck -fn "$A" >/dev/null; losetup -d "$A" "$B"; L=""
sfdisk -l "$SALIDA"
echo "Hecha: $SALIDA"
