#!/usr/bin/env python3
"""Genera un catálogo V4 para Imager, filtrando modelos por arquitectura."""
import json, pathlib, re, sys, datetime
official=json.loads(pathlib.Path(sys.argv[1]).read_text())
folder=pathlib.Path(sys.argv[2]); tag=sys.argv[3]; repo=sys.argv[4]
imager=official["imager"]
dev=imager["devices"]
all_tags=set(); tags64=set()
for d in dev:
    name=d.get("name","").lower()
    if "no filtering" in name or "sin filtro" in name: continue
    tags=set(d.get("tags",[]))
    all_tags |= tags
    if re.search(r'zero\s*2|(?:raspberry\s*pi|compute\s*module|\bpi)\s*[345]|\b400\b|\b500\b',name):
        tags64 |= tags
# Las etiquetas compartidas 32 bits no se usan para publicar la imagen arm64.
tags64={x for x in tags64 if "32bit" not in x}
if not all_tags or not tags64: raise SystemExit("No se pudieron reconocer los modelos oficiales")
out=[]
for bits,arch in [(32,"armv6"),(64,"arm64")]:
    m=json.loads((folder/f"dvlink-{bits}bits.json").read_text())
    assert m["arquitectura"]==arch
    for k in ("extract_sha256","image_download_sha256"):
        assert re.fullmatch(r"[a-f0-9]{64}",m[k])
    assert m["image_download_size"]>0 and m["extract_size"]>0
    out.append(dict(name=f"DvLink 2.0 · {bits} bits (PRUEBAS)",
      description="Hotspot digital preinstalado; imagen de prueba",
      website="https://dvlink.duckdns.org",
      url=f"https://github.com/{repo}/releases/download/{tag}/{m['archivo']}",
      release_date=datetime.date.today().isoformat(),
      architecture="armhf" if bits==32 else "arm64",init_format="cloudinit-rpi",
      devices=sorted(all_tags if bits==32 else tags64),
      **{k:m[k] for k in ("extract_size","extract_sha256","image_download_size","image_download_sha256")}))
print(json.dumps({"imager":imager,"os_list":out},indent=2,ensure_ascii=False))
