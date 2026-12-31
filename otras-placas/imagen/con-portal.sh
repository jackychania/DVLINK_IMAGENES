# Lo que añade hacer-imagen.sh con PORTAL=1. Se carga desde allí, con la tarjeta
# montada en $R. Todo se instala dentro de ella, no en este ordenador.
# DVLINK_FUERA: fichero con «export …» y ajustes de apt para salir a internet a
# través de un intermediario; no se queda en la imagen.
LEEME=LEEME-portal.txt
mount -t proc proc "$R/proc"; mount --bind /dev "$R/dev"; mount -t sysfs sys "$R/sys"
mount -t tmpfs tmpfs "$R/run"; mount -t tmpfs tmpfs "$R/tmp"
mkdir -p "$R/run/systemd/resolve"; cp -L /etc/resolv.conf "$R/run/systemd/resolve/stub-resolv.conf"
printf '#!/bin/sh\nexit 101\n' > "$R/usr/sbin/policy-rc.d"; chmod 755 "$R/usr/sbin/policy-rc.d" # nada se arranca aquí
[ -z "${DVLINK_FUERA:-}" ] || cp -r "$DVLINK_FUERA"/. "$R/run/"
mv "$R/etc/apt/sources.list.d" "$W/fuentes"; mkdir "$R/etc/apt/sources.list.d"
for x in "debian trixie trixie-updates" "debian-security trixie-security"; do
	set -- $x; d=$1; shift
	printf 'Types: deb\nURIs: https://deb.debian.org/%s\nSuites: %s\nComponents: main\nSigned-By: /usr/share/keyrings/debian-archive-keyring.gpg\n\n' "$d" "$*"
done > "$R/etc/apt/sources.list.d/imagen.sources"
cat > "$R/run/dentro.sh" <<'DENTRO'
set -euo pipefail
[ ! -f /run/salir.sh ] || . /run/salir.sh
export DEBIAN_FRONTEND=noninteractive SYSTEMD_OFFLINE=1 LANG=C.UTF-8
apt-get update -q
apt-get install -y -q --no-install-recommends network-manager dnsmasq-base wireless-regdb iw nftables
curl -fsSL --retry 3 -o /run/instalar.sh https://dvlink.duckdns.org/instalar
bash /run/instalar.sh </dev/null
systemctl enable -q NetworkManager.service
systemctl disable -q systemd-networkd.service systemd-networkd.socket systemd-networkd-wait-online.service || true
apt-get clean
DENTRO
chroot "$R" /bin/bash /run/dentro.sh
rm -f "$R/usr/sbin/policy-rc.d" "$R"/var/lib/apt/lists/*_* "$R/etc/apt/apt.conf.d/99fuera"
rm -rf "$R/etc/apt/sources.list.d"; mv "$W/fuentes" "$R/etc/apt/sources.list.d"
for d in dev sys run tmp proc; do umount "$R/$d"; done

# NetworkManager en vez de systemd-networkd, con lo mismo que pone el instalador en
# una Raspberry.
rm -f "$R"/etc/netplan/*.yaml
printf 'network:\n  version: 2\n  renderer: NetworkManager\n' > "$R/etc/netplan/10-dvlink.yaml"; chmod 600 "$R/etc/netplan/10-dvlink.yaml"
mkdir -p "$R/etc/NetworkManager/dnsmasq-shared.d" "$R/etc/NetworkManager/conf.d"
echo "address=/#/192.168.4.1" > "$R/etc/NetworkManager/dnsmasq-shared.d/dvlink.conf"
printf '[connection]\nwifi.powersave = 2\n' > "$R/etc/NetworkManager/conf.d/dvlink-wifi.conf"
sed -i 's/ -sin-wifi-propia//' "$R"/etc/systemd/system/dvlink{,@}.service.d/placa.conf

# Usuario y contraseña en la primera puesta en marcha, como en la Raspberry. Armbian
# encendería SSH al rehacer sus claves y DvLink creería que ya tiene: las hace ssh
# la primera vez que se enciende.
: > "$R/etc/dvlink/pide_acceso"; : > "$R/etc/dvlink/otra-placa-portal"
sed -i 's/^OPENSSHD_REGENERATE_HOST_KEYS=.*/OPENSSHD_REGENERATE_HOST_KEYS=false/' "$R/etc/default/armbian-firstrun"
rm -f "$R"/etc/ssh/ssh_host_*
mkdir -p "$R/etc/systemd/system/sshd-keygen.service.d"
printf '[Unit]\nConditionFirstBoot=\nConditionPathIsReadWrite=/etc/ssh\n' > "$R/etc/systemd/system/sshd-keygen.service.d/dvlink.conf"
mkdir -p "$R/var/lib/dvlink-estreno"; touch "$R/var/lib/dvlink-estreno/instalado"
# Nada de este ordenador ni común a todas las tarjetas.
: > "$R/etc/machine-id"; rm -f "$R/var/lib/dvlink"/*
