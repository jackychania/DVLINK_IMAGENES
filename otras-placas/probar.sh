#!/bin/bash
# Prueba preparar.sh sin ninguna placa: una carpeta hace de tarjeta, y systemctl
# y el instalador son de mentira. No toca este ordenador.
#   bash despliegue/otras-placas/probar.sh
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir "$T/falso"
printf '#!/bin/bash\necho "$*" >> %s/ordenes\ncase "$*" in "mask -q serial"*) ln -sf /dev/null %s/r/etc/systemd/system/serial-getty@ttyS0.service;; esac\n' "$T" "$T" > "$T/falso/systemctl"
printf '#!/bin/bash\n[ "$1" = -u ] && echo 0\n' > "$T/falso/id"
printf 'echo INSTALADOR; [ ! -e %s/falla ]\n' "$T" > "$T/instalar.sh"
chmod 755 "$T/falso"/*
E="$T/r/boot/armbianEnv.txt"

# placa COMPATIBLE MODELO SISTEMA CODIGO
placa() {
	rm -rf "$T/r" "$T/ordenes"; mkdir -p "$T/r"/{proc/device-tree,etc/systemd/system,boot}
	printf '%s\0allwinner,x\0' "$1" > "$T/r/proc/device-tree/compatible"; printf '%s\0' "$2" > "$T/r/proc/device-tree/model"
	printf 'ID=%s\nVERSION_CODENAME=%s\nPRETTY_NAME="%s %s"\n' "$3" "$4" "$3" "$4" > "$T/r/etc/os-release"
	# Sin salto de línea al final, a propósito.
	printf 'verbosity=1\nconsole=both\noverlay_prefix=%s\noverlays=usbhost2\nrootdev=UUID=x' "${5:-}" > "$E"
	for d in overlay allwinner/overlay; do mkdir -p "$T/r/boot/dtb/$d"; done
}
hay() { for a in $2; do touch "$T/r/boot/dtb/${3:-}overlay/$1-$a.dtbo"; done; }
correr() { PATH="$T/falso:$PATH" DVLINK_RAIZ="$T/r" DVLINK_MAQUINA="${M:-armv7l}" DVLINK_INSTALADOR="$T/instalar.sh" bash "$AQUI/preparar.sh" "$@" > "$T/salida" 2>&1; }
mal() { echo "MAL: $*"; cat "$T/salida"; cat "$E" 2>/dev/null; exit 1; }
foto() { (cd "$T/r" && find . -type f -o -type l | sort | xargs sha256sum 2>/dev/null; true); }

n=0
while IFS='|' read -r c nombre pre serie aj consola b r; do
	[ "$b$r" = -- ] || [ "$b" != "$r" ] || mal "$nombre: BOOT0 y RESET iguales"
	placa "$c" "$nombre" debian trixie "$pre"; hay "$pre" "$aj" "$([ "$pre" = sun8i-h3 ] || echo allwinner/)"
	cp "$E" "$T/original"; antes="$(foto)"
	correr --ver || mal "$nombre --ver"; [ "$antes" = "$(foto)" ] || mal "$nombre: --ver ha tocado algo"
	correr || mal "$nombre"
	grep -q INSTALADOR "$T/salida" || mal "$nombre: sin instalador"
	grep -qx "overlays=usbhost2 $aj" "$E" || mal "$nombre: ajustes"
	grep -qx "overlay_prefix=$pre" "$E" || mal "$nombre: prefijo"
	grep -qx "rootdev=UUID=x" "$E" || mal "$nombre: se ha perdido el disco de arranque"
	grep -q "KERNELS==\"$serie.serial\"" "$T/r/etc/udev/rules.d/99-dvlink-placa.rules" || mal "$nombre: puerto"
	if [ "$consola" = si ]; then
		grep -qx console=none "$E" && grep -qx extraargs=console=tty1 "$E" || mal "$nombre: consola"
	else
		grep -qx console=both "$E" || mal "$nombre: no había que tocar la consola"
	fi
	for u in dvlink dvlink@; do
		grep -q '^ExecStart=/usr' "$T/r/etc/systemd/system/$u.service.d/placa.conf" || mal "$nombre: servicio"
		! grep -q -- '-sim' "$T/r/etc/systemd/system/$u.service.d/placa.conf" || mal "$nombre: sigue simulado"
	done
	! "$T/r/usr/local/lib/dvlink-placa/stm32flash" 2>/dev/null || mal "$nombre: deja grabar firmware"
	una="$(foto)"; correr || mal "$nombre, segunda vez"; [ "$una" = "$(foto)" ] || mal "$nombre: repetirlo cambia algo"
	ln -s x "$T/r/etc/systemd/system/otro"; correr --quitar || mal "$nombre --quitar"
	cmp -s "$E" "$T/original" || mal "$nombre: --quitar no lo deja como estaba"
	[ ! -e "$T/r/etc/udev/rules.d/99-dvlink-placa.rules" ] || mal "$nombre: queda la regla"
	n=$((n + 1))
done < <(sed -n "/<<'FICHAS'/,/^FICHAS/p" "$AQUI/preparar.sh" | grep '|')
[ "$n" -ge 11 ] || mal "solo se han probado $n fichas"

# No tocar nada si no se puede.
rechaza() { local a; a="$(foto)"; ! correr "${@:2}" || mal "$1: tenía que negarse"; [ "$a" = "$(foto)" ] || mal "$1: se ha negado, pero ha tocado algo"; }
placa sinovoip,bpi-m2-zero "Banana Pi" debian trixie sun8i-h3; rechaza "sin el ajuste en Armbian"
hay sun8i-h3 "uart3 i2c0"; M=armv6l rechaza "procesador sin programas"
rm "$E"; rechaza "sin Armbian"; correr --solo-usb || mal "por USB, sin Armbian"
placa sinovoip,bpi-m2-zero "Banana Pi" ubuntu resolute sun8i-h3; hay sun8i-h3 "uart3 i2c0"; rechaza "Ubuntu"
placa raspberrypi,3-model-b "Raspberry Pi 3" debian trixie; rechaza "Raspberry"
placa rara,placa "Placa rara" debian bookworm; cp "$E" "$T/original"; M=aarch64 correr || mal "placa desconocida"
cmp -s "$E" "$T/original" || mal "desconocida: ha tocado el arranque"; grep -q 'rara,placa' "$T/salida" || mal "no dice cómo añadirla"
[ -e "$T/r/etc/systemd/system/dvlink.service.d/placa.conf" ] || mal "desconocida: sigue simulada"
# Un instalador que falla no se da por bueno.
touch "$T/falla"; ! correr || mal "instalador fallido dado por bueno"
echo "BIEN: $n placas con pines, y lo que tiene que rechazar."
