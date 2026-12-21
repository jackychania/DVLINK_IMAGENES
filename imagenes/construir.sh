#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
AQUI="$(cd "$(dirname "$0")" && pwd)"
ARQ="${1:?armv6 o arm64}"
SNAP="$(cd "${2:?instantánea}" && pwd)"
mkdir -p "${3:?salida}"
OUT="$(cd "$3" && pwd)"
case "$ARQ" in
  armv6) BRANCH=master; MACHINE=armv6l; BITS=32 ;;
  arm64) BRANCH=arm64; MACHINE=aarch64; BITS=64 ;;
  *) exit 2 ;;
esac
SHA="$(cat "$SNAP/pigen-$ARQ.txt")"
grep -Eq '^[0-9a-f]{40}$' <<< "$SHA"
WORK="$(mktemp -d "${RUNNER_TEMP:-/tmp}/dvlink-pigen-$ARQ.XXXXXXXX")"
trap 'sudo rm -rf "$WORK"' EXIT
git init -q "$WORK"
git -C "$WORK" fetch -q --depth=1 https://github.com/RPi-Distro/pi-gen.git "$SHA"
git -C "$WORK" checkout -q --detach FETCH_HEAD
[ "$(git -C "$WORK" rev-parse HEAD)" = "$SHA" ]
cp -a "$AQUI/stage-dvlink" "$WORK/"
F="$WORK/stage-dvlink/00-dvlink/files"
mkdir -p "$F"
cp "$SNAP/"{version.txt,SHA256SUMS,instalar.sh,compilar.sh} "$F"
cp "$SNAP/dvlink-$ARQ" "$F/"
cp "$SNAP/programas-$ARQ-trixie.tar.gz" "$F/programas.tar.gz"
printf '%s\n' "$MACHINE" > "$F/maquina"
# La versión estable anterior no admite DVLINK_LOCAL; adaptar SOLO la copia
# temporal del instalador, nunca sustituir el original publicado.
python3 - "$F/instalar.sh" <<'PY'
import re,sys,pathlib
p=pathlib.Path(sys.argv[1]); s=p.read_text()
if 'DVLINK_LOCAL' not in s:
    s,n=re.subn(r'^bajar\(\) \{[^\n]*\}$', lambda m:'bajar() { cp "${DVLINK_LOCAL:?}/$1" "$TMP/$1" || falla "falta $1 en la instantánea"; }', s, count=1,flags=re.M)
    if n!=1: raise SystemExit("Instalador desconocido: falta modo local")
old='case "$(uname -m)" in'
if s.count(old)!=1: raise SystemExit("Instalador desconocido: falta arquitectura")
s=s.replace(old,'case "${DVLINK_IMAGE_MACHINE:?}" in',1)
p.write_text(s)
PY
cat > "$WORK/config" <<CFG
IMG_NAME=dvlink-${BITS}bits
RELEASE=trixie
TARGET_HOSTNAME=dvlink
LOCALE_DEFAULT=es_ES.UTF-8
KEYBOARD_KEYMAP=es
KEYBOARD_LAYOUT="Spanish"
TIMEZONE_DEFAULT=Europe/Madrid
WPA_COUNTRY=ES
ENABLE_SSH=0
STAGE_LIST="stage0 stage1 stage2 stage-dvlink"
DEPLOY_COMPRESSION=xz
CFG
touch "$WORK/stage2/SKIP_IMAGES"
(cd "$WORK"; ./build-docker.sh -c config)
mapfile -t images < <(find "$WORK/deploy" -maxdepth 1 -type f -name '*.img.xz')
[ "${#images[@]}" -eq 1 ] || { echo "No se encontró exactamente una imagen"; exit 1; }
IMG="$OUT/dvlink-${BITS}bits.img.xz"
sudo cp "${images[0]}" "$IMG"; sudo chown "$(id -u):$(id -g)" "$IMG"
python3 "$AQUI/metadatos.py" "$IMG" "$ARQ" "$SNAP" > "$OUT/dvlink-${BITS}bits.json"
