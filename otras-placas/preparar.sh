#!/bin/bash
# DvLink en placas que no son Raspberry (EN PRUEBAS).
#
#   sudo bash preparar.sh --ver       dice qué placa es y qué haría, sin tocar nada
#   sudo bash preparar.sh             la prepara e instala DvLink
#   sudo bash preparar.sh --solo-usb  sin tocar los pines: solo placas MMDVM por USB
#   sudo bash preparar.sh --quitar    deshace lo que puso este guion
#
# Necesita Debian 12 o 13 (Armbian lo es). Deja la placa como DvLink espera
# encontrar una Raspberry, así que el programa DvLink y su instalador no cambian:
#   - enciende el puerto de los pines 8 y 10 y lo llama /dev/ttyAMA0;
#   - enciende el I2C de los pines 3 y 5, para la pantallita;
#   - quita el modo simulado, que el instalador pone en todo lo que no es Raspberry.
# No protege la tarjeta, no abre la Wi-Fi propia y no deja grabar firmware.
# Qué placas hay: las fichas de abajo.
set -euo pipefail

# Una ficha por placa: compatible (device tree) | nombre | prefijo de Armbian |
# puerto de los pines 8 y 10 | ajustes de Armbian que lo encienden, con el I2C |
# ¿es la consola? | BOOT0 (pin 38) | RESET (pin 40).
# BOOT0 y RESET son los números de Linux; aún no se usan («-» = no tiene esos pines).
fichas() {
	cat <<'FICHAS'
sinovoip,bpi-m2-zero|Banana Pi M2 Zero|sun8i-h3|1c28c00|uart3 i2c0|no|21|20
sinovoip,bpi-m4-zero|Banana Pi M4 Zero|sun50i-h616|5001000|bananapi-m4-pi-13-14-uart4 bananapi-m4-pi-5-6-i2c0|no|260|259
xunlong,orangepi-zero2w|Orange Pi Zero 2W|sun50i-h616|5000000|i2c1-pi|si|260|259
xunlong,orangepi-pc|Orange Pi PC|sun8i-h3|1c28c00|uart3 i2c0|no|198|199
xunlong,orangepi-pc-plus|Orange Pi PC Plus|sun8i-h3|1c28c00|uart3 i2c0|no|198|199
xunlong,orangepi-one|Orange Pi One|sun8i-h3|1c28c00|uart3 i2c0|no|198|199
xunlong,orangepi-lite|Orange Pi Lite|sun8i-h3|1c28c00|uart3 i2c0|no|198|199
xunlong,orangepi-plus2e|Orange Pi Plus 2E|sun8i-h3|1c28c00|uart3 i2c0|no|198|199
friendlyarm,nanopi-neo|NanoPi NEO|sun8i-h3|1c28400|uart1 i2c0|no|-|-
friendlyarm,nanopi-neo-air|NanoPi NEO Air|sun8i-h3|1c28400|uart1 i2c0|no|-|-
friendlyarm,nanopi-neo2|NanoPi NEO 2|sun50i-h5|1c28400|uart1 i2c0|no|-|-
FICHAS
}

main() {
BASE="${DVLINK_BASE:-https://dvlink.duckdns.org}"
R="${DVLINK_RAIZ:-}" # otra carpeta en las pruebas
ENV="$R/boot/armbianEnv.txt"
ANTES="$ENV.antes-de-dvlink"
REGLA="$R/etc/udev/rules.d/99-dvlink-placa.rules"
UNIDADES="$R/etc/systemd/system"
ORDENES="$R/usr/local/lib/dvlink-placa"

falla() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
MODO="${1:-instalar}"
case "$MODO" in instalar | --ver | --solo-usb | --quitar) ;; *) falla "no conozco «$MODO»." ;; esac
[ "$MODO" = --ver ] || [ "$(id -u)" = 0 ] || falla "hay que ejecutarlo con sudo."

if [ "$MODO" = --quitar ]; then
	[ ! -e "$ANTES" ] || mv "$ANTES" "$ENV"
	rm -f "$REGLA" "$UNIDADES"/dvlink{,@}.service.d/placa.conf "$ORDENES/stm32flash"
	[ ! -L "$UNIDADES/serial-getty@ttyS0.service" ] || systemctl unmask -q serial-getty@ttyS0.service
	systemctl daemon-reload
	echo "Quitado. Al reiniciar, la placa queda como estaba (DvLink sigue instalado, en modo simulado)."
	return 0
fi

MODELO="$(tr -d '\0' < "$R/proc/device-tree/model" 2>/dev/null || true)"
[[ "${MODELO,,}" != *raspberry* ]] || falla "esto es una Raspberry: usa el instalador normal de DvLink."
. "$R/etc/os-release"
case "${ID:-}-${VERSION_CODENAME:-}" in
	debian-trixie | debian-bookworm) ;;
	*) falla "hace falta Debian 12 o 13 (aquí hay ${PRETTY_NAME:-otro sistema}). En Armbian, elige la imagen que pone «Debian» y «Trixie»." ;;
esac
case "${DVLINK_MAQUINA:-$(uname -m)}" in
	armv7l | aarch64 | x86_64) ;;
	*) falla "no hay programas de radio para este procesador (${DVLINK_MAQUINA:-$(uname -m)})." ;;
esac

FICHA=""
if [ "$MODO" != --solo-usb ]; then
	while read -r c; do
		FICHA="$(fichas | awk -F'|' -v c="$c" '$1==c')"
		[ -z "$FICHA" ] || break
	done < <(tr '\0' '\n' < "$R/proc/device-tree/compatible" 2>/dev/null)
fi
echo "Placa:   ${MODELO:-ordenador}"
echo "Sistema: ${PRETTY_NAME:-$VERSION_CODENAME}"
if [ -n "$FICHA" ]; then
	IFS='|' read -r _ NOMBRE PREFIJO SERIE AJUSTES CONSOLA _ _ <<<"$FICHA"
	[ -f "$ENV" ] || falla "conozco la $NOMBRE, pero solo con Armbian (no está $ENV). Con --solo-usb vale para placas por USB."
	for a in $AJUSTES; do
		[ -e "$R/boot/dtb/overlay/$PREFIJO-$a.dtbo" ] || [ -e "$R/boot/dtb/allwinner/overlay/$PREFIJO-$a.dtbo" ] || falla "este Armbian no trae el ajuste «$PREFIJO-$a»: actualízalo. No se ha tocado nada."
	done
	echo "Pines:   $NOMBRE, puerto $SERIE; se encienden: $AJUSTES"
	[ "$CONSOLA" = no ] || echo "         Ese puerto es también la consola: se le quita."
else
	echo "Pines:   no los conozco en esta placa; solo valdrán las placas MMDVM por USB."
	[ -z "$MODELO" ] || echo "         Para añadirla: $(tr '\0' ' ' < "$R/proc/device-tree/compatible" 2>/dev/null)"
fi
[ "$MODO" != --ver ] || { echo "No se ha tocado nada."; return 0; }

[ -z "$FICHA" ] || encender_pines
sin_simular
systemctl daemon-reload

echo
if [ -n "${DVLINK_INSTALADOR:-}" ]; then
	bash "$DVLINK_INSTALADOR" </dev/null
else
	T="$(mktemp)"
	curl -fsSL --retry 3 -o "$T" "$BASE/instalar" || falla "no se pudo descargar el instalador de $BASE. Se puede repetir."
	DVLINK_BASE="$BASE" bash "$T" </dev/null
	rm -f "$T"
fi
echo
if [ -n "$FICHA" ]; then
	echo "IMPORTANTE: reinicia (sudo reboot) para encender los pines."
fi
echo "EN PRUEBAS: usa solo el Loro DvLink y no grabes firmware desde aquí."
}

# valor CLAVE: lo que dice ahora armbianEnv.txt.
valor() { sed -n "s/^$1=//p" "$ENV" | tail -1; }

# poner CLAVE VALOR, en la copia nueva.
poner() {
	grep -v "^$1=" "$ENV.nuevo" > "$ENV.tmp" || true
	echo "$1=$2" >> "$ENV.tmp"
	mv "$ENV.tmp" "$ENV.nuevo"
}

# con «palabras de antes» «palabras nuevas»: todas, sin repetir.
con() { printf '%s\n' $1 $2 | awk '!v[$0]++' | paste -sd' '; }

encender_pines() {
	[ -e "$ANTES" ] || cp "$ENV" "$ANTES"
	sed -e '$a\' "$ENV" > "$ENV.nuevo" # acaba en salto de línea
	poner overlay_prefix "$(con "$(valor overlay_prefix)" "$PREFIJO")"
	poner overlays "$(con "$(valor overlays)" "$AJUSTES")"
	if [ "$CONSOLA" = si ]; then
		# «display» no basta: en estos procesadores Armbian deja también la serie.
		poner console none
		poner extraargs "$(con "$(valor extraargs)" console=tty1)"
		systemctl mask -q serial-getty@ttyS0.service
	fi
	sync
	mv "$ENV.nuevo" "$ENV"
	# Por la dirección del puerto y no por su número (ttyS3…), que puede cambiar.
	mkdir -p "${REGLA%/*}"
	echo "SUBSYSTEM==\"tty\", KERNEL==\"ttyS*\", KERNELS==\"$SERIE.serial\", SYMLINK+=\"ttyAMA0\"" > "$REGLA"
}

# sin_simular: el arranque de DvLink sin «-sim». Va aparte del servicio, así que
# lo respetan el instalador y «Actualizar».
sin_simular() {
	local de placa otro=""
	[ "$BASE" = https://dvlink.duckdns.org ] || otro=" -servidor $BASE"
	for de in dvlink dvlink@; do
		placa=""; [ "$de" = dvlink ] || placa=" -placa %i"
		mkdir -p "$UNIDADES/$de.service.d"
		cat > "$UNIDADES/$de.service.d/placa.conf" <<UNIT
[Service]
Environment=PATH=/usr/local/lib/dvlink-placa:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
ExecStart=
ExecStart=/usr/local/bin/dvlink$placa -mmdvmcal /opt/dvlink/bin/MMDVMCal -sin-wifi-propia$otro
UNIT
	done
	# Grabar firmware usa los pines de la Raspberry: aquí, no.
	mkdir -p "$ORDENES"
	printf '#!/bin/sh\necho "En esta placa DvLink todavía no graba el firmware." >&2\nexit 1\n' > "$ORDENES/stm32flash"
	chmod 755 "$ORDENES/stm32flash"
}

main "$@"
