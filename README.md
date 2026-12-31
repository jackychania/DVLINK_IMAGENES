# DvLink 2.0 — Imágenes para Raspberry Pi

Raspberry Pi OS Lite (Trixie) con DvLink ya instalado: se graba en la tarjeta,
se enciende y se añade el hotspot en <https://dvlink.duckdns.org>.

- [32 bits](https://dvlink.duckdns.org/imagen/32): Zero W y todas las demás.
- [64 bits](https://dvlink.duckdns.org/imagen/64): Zero 2 W, Pi 3, Pi 4 y Pi 5.

**Con Raspberry Pi Imager 2:** Opciones de la aplicación > Repositorio de
contenido > URL personalizada, y pega
`https://raw.githubusercontent.com/jackychania/DVLINK_IMAGENES/main/imager.json`.

La guía completa está en la web, en «Ayuda». Aquí quedan la última imagen
de cada tipo y la anterior. No llevan contraseñas ni claves, y SSH viene apagado.

Se fabrican solas con pi-gen cada lunes de madrugada, después de
[los programas](https://github.com/jackychania/DVLINK_PROGRAMAS), con lo último de
los dos. También al cambiar la receta o, cualquier día, al pulsar
«Run workflow» en [Actions](https://github.com/jackychania/DVLINK_IMAGENES/actions). Se comprueba la suma
SHA256 de todo lo que entra, y solo se publican si han salido bien las dos.
