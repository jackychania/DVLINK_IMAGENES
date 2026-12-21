#!/usr/bin/env bash
# Congela los insumos públicos de una versión servida y de los programas.
set -euo pipefail
export LC_ALL=C
BASE="https://dvlink.duckdns.org"
OUT="${1:-snapshot}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
fetch() { curl --fail --silent --show-error --location --retry 3 "$1" -o "$2"; }
for f in version.txt SHA256SUMS instalar.sh compilar.sh dvlink-armv6 dvlink-arm64; do
  url="$BASE/descargas/$f"
  [ "$f" != instalar.sh ] || url="$BASE/instalar"
  fetch "$url" "$OUT/$f"
done
v="$(cat "$OUT/version.txt")"
[[ "$v" =~ ^[A-Za-z0-9._-]+$ && "$v" != "." && "$v" != ".." ]] || { echo "Versión inválida"; exit 1; }
fetch "$BASE/descargas/version.txt" "$OUT/version-final.txt"
cmp "$OUT/version.txt" "$OUT/version-final.txt" || { echo "El VPS cambió de versión durante la captura"; exit 1; }
rm "$OUT/version-final.txt"
for f in instalar.sh compilar.sh dvlink-armv6 dvlink-arm64; do
  (cd "$OUT"; grep -E "^[a-fA-F0-9]{64} [ *]$f\$" SHA256SUMS | sha256sum --strict -c -)
done
# Paquetes completos publicados, nunca compilaciones no verificadas en la Pi.
gh api "repos/jackychania/DVLINK_PROGRAMAS/releases?per_page=100" > "$OUT/releases.json"
for arq in armv6 arm64; do
  name="programas-$arq-trixie.tar.gz"
  url="$(jq -er --arg n "$name" '[.[].assets[] | select(.name==$n) | .browser_download_url][0]' "$OUT/releases.json")"
  fetch "$url" "$OUT/$name"
  fetch "${url%/*}/SHA256SUMS" "$OUT/sumas-$arq.txt"
  (cd "$OUT"; grep -E "^[a-fA-F0-9]{64} [ *]$name\$" "sumas-$arq.txt" | sha256sum --strict -c -)
  printf '%s\n' "$url" > "$OUT/origen-$arq.txt"
done
rm "$OUT/releases.json"
for arq in armv6 arm64; do
  branch=master
  [ "$arq" != arm64 ] || branch=arm64
  git ls-remote https://github.com/RPi-Distro/pi-gen.git "refs/heads/$branch" | cut -f1 > "$OUT/pigen-$arq.txt"
  grep -Eq '^[0-9a-f]{40}$' "$OUT/pigen-$arq.txt"
done
echo "DvLink $v: instantánea verificada para ambas arquitecturas"
