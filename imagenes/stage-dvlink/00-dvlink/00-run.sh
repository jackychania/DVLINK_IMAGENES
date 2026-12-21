#!/bin/bash -e
# Instala en el rootfs con la instantánea verificada, no con el binario
# mutable del VPS. Primera imagen candidata: sin cerrar la tarjeta antes de
# cloud-init/resize/NetworkManager; la protección se validará físicamente.
# pi-gen monta tmpfs encima de /tmp al entrar en on_chroot.
# Los insumos deben estar en una ruta que no quede oculta por ese montaje.
install -d "${ROOTFS_DIR}/opt/dvlink-bundle" "${ROOTFS_DIR}/opt/dvlink"
cp files/{version.txt,SHA256SUMS,instalar.sh,compilar.sh,dvlink-*,maquina,programas.tar.gz} "${ROOTFS_DIR}/opt/dvlink-bundle/"
test -s "${ROOTFS_DIR}/opt/dvlink-bundle/instalar.sh"
on_chroot <<'CHROOT'
set -e
cd /opt/dvlink-bundle
test -s instalar.sh
tar -xzf programas.tar.gz -C /opt/dvlink
test -x /opt/dvlink/programas/MMDVM-Host
mkdir -p /usr/local/share/dvlink
cp -r /opt/dvlink/recursos/. /usr/local/share/dvlink/
[ ! -f /opt/dvlink/VERSIONES.txt ] || mv /opt/dvlink/VERSIONES.txt /opt/dvlink/VERSIONES-inicial.txt
DVLINK_IMAGE_MACHINE="$(cat maquina)" DVLINK_LOCAL=/opt/dvlink-bundle DVLINK_IMAGEN=1 DVLINK_SOLO_LECTURA=0 bash instalar.sh
test -x /opt/dvlink/dvlink/actual/dvlink
test -x /usr/bin/cloud-init
test -s /etc/dvlink/firma.pub
rm -rf /opt/dvlink-bundle
# La identidad del sistema debe generarse individualmente en cada tarjeta.
truncate -s 0 /etc/machine-id
rm -f /etc/ssh/ssh_host_*_key /etc/ssh/ssh_host_*_key.pub
apt-get clean
CHROOT
# NetworkManager escribe su resolv.conf en RAM.
ln -sfn /run/NetworkManager/resolv.conf "${ROOTFS_DIR}/etc/resolv.conf"
