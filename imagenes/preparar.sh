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
  url="$(jq -er --arg n "$name" '[sort_by(.published_at) | reverse | .[].assets[] | select(.name==$n) | .browser_download_url][0]' "$OUT/releases.json")"
  fetch "$url" "$OUT/$name"
  fetch "${url%/*}/SHA256SUMS" "$OUT/sumas-$arq.txt"
  (cd "$OUT"; grep -E "^[a-fA-F0-9]{64} [ *]$name\$" "sumas-$arq.txt" | sha256sum --strict -c -)
  printf '%s\n' "$url" > "$OUT/origen-$arq.txt"
  # El paquete completo solo sale cuando se compila todo; los lunes suele salir
  # suelto lo que ha cambiado. Eso se pone encima, comprobado igual.
  tag="$(basename "${url%/*}")"
  jq -r --arg t "$tag" --arg c "$arq-trixie" '
    (.[] | select(.tag_name==$t) | .published_at) as $desde
    | [sort_by(.published_at)[] | select(.published_at > $desde) | .assets[]
       | (.name | capture("^(?<f>[A-Za-z0-9_-]+)-" + $c + "-[0-9a-f]+[.]tar[.]gz$")) as $m
       | select($m.f != "codigo")
       | {f: $m.f, u: .browser_download_url}]
    | group_by(.f)[] | last | "\(.f) \(.u)"' "$OUT/releases.json" > "$OUT/sueltos.txt"
  if [ -s "$OUT/sueltos.txt" ]; then
    J="$(mktemp -d)"
    tar -xzf "$OUT/$name" -C "$J"
    while read -r fuente u; do
      fetch "$u" "$OUT/${u##*/}"
      fetch "${u%/*}/SHA256SUMS" "$OUT/sumas-suelto.txt"
      (cd "$OUT"; grep -E "^[a-fA-F0-9]{64} [ *]${u##*/}\$" sumas-suelto.txt | sha256sum --strict -c -)
      tar -xzf "$OUT/${u##*/}" -C "$J"
      { grep -v "^$fuente " "$J/VERSIONES.txt"; cat "$J/VERSION-$fuente.txt"; } | sort > "$J/v" && mv "$J/v" "$J/VERSIONES.txt"
      rm "$J/VERSION-$fuente.txt" "$OUT/${u##*/}" "$OUT/sumas-suelto.txt"
      printf '%s\n' "$u" >> "$OUT/origen-$arq.txt"
    done < "$OUT/sueltos.txt"
    test -x "$J/programas/MMDVM-Host"
    tar -C "$J" -czf "$OUT/$name" programas recursos VERSIONES.txt
    echo "Programas de $arq:"; cat "$J/VERSIONES.txt"
    rm -rf "$J"
  fi
  rm "$OUT/sueltos.txt"
done
rm "$OUT/releases.json"
for arq in armv6 arm64; do
  branch=master
  [ "$arq" != arm64 ] || branch=arm64
  git ls-remote https://github.com/RPi-Distro/pi-gen.git "refs/heads/$branch" | cut -f1 > "$OUT/pigen-$arq.txt"
  grep -Eq '^[0-9a-f]{40}$' "$OUT/pigen-$arq.txt"
done
echo "DvLink $v: instantánea verificada para ambas arquitecturas"
