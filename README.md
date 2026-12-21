# DvLink 2.0 — Imágenes para Raspberry Pi (PRUEBAS)

Fabricación de Raspberry Pi OS Lite (Trixie), con DvLink preinstalado.
El flujo fabrica **32 bits (ARMv6)** y **64 bits (ARM64)** en paralelo; emplea
pi-gen y captura una sola versión pública del servidor, sus binarios y
programas de radio publicados. Registra el commit de pi-gen y verifica SHA256.

- [Acciones de fabricación](https://github.com/jackychania/DVLINK_IMAGENES/actions)
- [Imágenes publicadas](https://github.com/jackychania/DVLINK_IMAGENES/releases)
- Catálogo de pruebas: https://raw.githubusercontent.com/jackychania/DVLINK_IMAGENES/main/imager.json

En Raspberry Pi Imager 2, usar la URL del catálogo en Opciones de la
aplicación > Repositorio de contenido > URL personalizada (o abrir desde
una página el enlace `rpi-imager://open?repo=...`). El catálogo queda vacío
hasta que se hayan fabricado y publicado correctamente **las dos** imágenes.

**No son estables.** Probar únicamente con una tarjeta de reserva.
La primera fabricación no fuerza la raíz a solo lectura, para permitir que
cloud-init, el redimensionado y los ajustes de Wi-Fi se completen. Queda
pendiente verificar el arranque en Zero W y Pi de 64 bits, la identidad
individual, la red de configuración, la protección de tarjeta y el vínculo
con código. SSH deshabilitado de fábrica; puede configurarse en Imager.
No se incluyen contraseñas ni claves privadas del VPS.

El flujo se inicia manualmente en Actions o al cambiar la receta. No
modifica RADIO, DVLINK_PROGRAMAS, el VPS ni los hotspots instalados.
