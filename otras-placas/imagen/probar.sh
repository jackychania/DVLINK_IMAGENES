#!/bin/bash
# Prueba lo delicado de dvlink-estreno sin placa: leer wifi.txt tal como lo guarda
# Windows y pasarlo a netplan. No toca este ordenador. Necesita python3-yaml.
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"; T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir "$T/falso"; for o in netplan sync; do printf '#!/bin/sh\nexit 0\n' > "$T/falso/$o"; done; chmod 755 "$T/falso"/*
sed "s#^PLAN=.*#PLAN=$T/plan.yaml#; s#^WLAN=.*#WLAN=$T#" "$AQUI/dvlink-estreno" > "$T/estreno"
export DVLINK_TARJETA="$T" PATH="$T/falso:$PATH"
n=0
# caso RED CLAVE PAIS-ESCRITO PAIS-PUESTO [texto delante]
caso() {
	{ printf '%s' "${5:-}"; sed -e "s/^red=.*/red=@R/;s/^clave=.*/clave=@C/;s/^pais=.*/pais=$3/" "$AQUI/wifi.txt" | R="$1" C="$2" perl -pe 's/\@R/$ENV{R}/; s/\@C/$ENV{C}/; s/\n/\r\n/'; } > "$T/wifi.txt"
	rm -f "$T/plan.yaml"
	bash -c '. "$0" funciones; poner_wifi' "$T/estreno" >/dev/null
	R="$1" C="$2" P="$4" python3 -I - "$T/plan.yaml" <<'PY'
import os,sys,yaml
w=yaml.safe_load(open(sys.argv[1]))["network"]["wifis"]["wlan0"]; e=os.environ
(red,ap),=w["access-points"].items()
assert red==e["R"],(red,e["R"]); assert ap.get("password","")==e["C"],(ap,e["C"]); assert w["regulatory-domain"]==e["P"],w
PY
	[ "$(stat -c %a "$T/plan.yaml")" = 600 ]
	! grep -qF "${2:-no hay clave}" "$T/estado.txt" || { echo "MAL: la contraseña sale en estado.txt"; exit 1; }
	bash -c '. "$0" funciones; vaciar red; vaciar clave; [ -z "$(campo red)$(campo clave)" ]; ! poner_wifi' "$T/estreno"
	n=$((n + 1))
}
caso 'MiWiFi_2G' 'clave1234' ES ES
caso 'Casa de Ana #1' 'a=b"c\d#e $f `g`' es ES
caso "L'Hotspot: ñandú" "'comillas' y % & ! {x}" PT PT
caso 'Abierta' '' '' ES
caso 'Con BOM' '12345678' ES ES $'\xEF\xBB\xBF'
printf 'red=x\r\nclave=corta\r\n' > "$T/wifi.txt"; rm -f "$T/plan.yaml"
! bash -c '. "$0" funciones; poner_wifi' "$T/estreno" >/dev/null || { echo "MAL: acepta una contraseña corta"; exit 1; }
[ ! -e "$T/plan.yaml" ]
echo "BIEN: $n Wi-Fi distintas, y la contraseña corta rechazada."

# La imagen con portal: recién encendida, NetworkManager puede no guardar la Wi-Fi a
# la primera, o guardarla y decir que no. Ni se rinde ni la pone dos veces.
# falso/nmcli: falla $FALLA veces; con GUARDA=1 la guarda aunque diga que no.
cat > "$T/falso/nmcli" <<'NM'
#!/bin/bash
case "$*" in
*"general"*) exit 0 ;;
"connection add"*)
	echo x >> "$D/veces"
	if [ "$(wc -l < "$D/veces")" -gt "$FALLA" ] || [ "$GUARDA" = 1 ]; then echo "$8" >> "$D/red"; fi
	[ "$(wc -l < "$D/veces")" -gt "$FALLA" ] ;;
*"connection.uuid connection show uuid"*) grep -qx "${!#}" "$D/red" 2>/dev/null ;;
*"connection up uuid"*) grep -qx "${!#}" "$D/red" && touch "$D/subida" ;;
esac
NM
printf '#!/bin/sh\nexit 0\n' > "$T/falso/iw"; chmod 755 "$T/falso/nmcli" "$T/falso/iw"
# nm FALLA GUARDA VECES SUBE
nm() {
	export D="$T/nm" FALLA=$1 GUARDA=$2 DVLINK_INTENTOS=5 DVLINK_PAUSA=0; rm -rf "$D"; mkdir "$D"
	bash -c '. "$0" funciones; poner_en_nm Casa clave1234 ES' "$T/estreno" >/dev/null
	[ "$(wc -l < "$D/veces")" = "$3" ] && [ "$(ls "$D" | grep -c subida)" = "$4" ] || { echo "MAL: nm $*"; exit 1; }
}
nm 0 0 1 1; nm 3 0 4 1; nm 9 1 1 1; nm 9 0 5 0
echo "BIEN: si NetworkManager tarda en estar listo, se insiste sin repetir la Wi-Fi."
