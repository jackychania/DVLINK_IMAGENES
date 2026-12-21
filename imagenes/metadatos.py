#!/usr/bin/env python3
"""Metadatos reales del fichero comprimido y descomprimido, sin guardar otro IMG."""
import hashlib, json, lzma, pathlib, sys
p=pathlib.Path(sys.argv[1]); arq=sys.argv[2]; snap=pathlib.Path(sys.argv[3])
size=p.stat().st_size
if not 0<size<2*1024**3: raise SystemExit("La imagen no cabe en un asset de GitHub Releases")
def stream(f):
    n=0; h=hashlib.sha256()
    while b:=f.read(4*1024*1024):
        h.update(b); n+=len(b)
    return n,h.hexdigest()
with p.open("rb") as f: _, compressed=stream(f)
with lzma.open(p,"rb") as f: raw_size,raw_hash=stream(f)
if raw_size<=0: raise SystemExit("Imagen vacía")
print(json.dumps({"archivo":p.name,"arquitectura":arq,"image_download_size":size,
    "image_download_sha256":compressed,"extract_size":raw_size,"extract_sha256":raw_hash,
    "dvlink":(snap/"version.txt").read_text().strip(),
    "pi_gen":(snap/f"pigen-{arq}.txt").read_text().strip(),
    "programas":(snap/f"origen-{arq}.txt").read_text().strip()
},indent=2))
