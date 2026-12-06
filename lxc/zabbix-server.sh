#!/usr/bin/env bash
# Zabbix Server 7.0 LTS + MySQL + Apache frontend, Ubuntu 24.04 (vagy Debian 12/13) LXC-ben.
# A kurzus zabbix.txt-jének lépései (https://arato.inf.unideb.hu/bertok.csanad/zabbix.txt), automatizálva.
# Futtatás: a Zabbix CT KONZOLJÁBAN (Proxmox GUI), rootként:
#   curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/lxc/zabbix-server.sh | bash
set -euo pipefail
PASS=${PASS:-student}
ZABBIX_VER=${ZABBIX_VER:-7.0}
export DEBIAN_FRONTEND=noninteractive
. /etc/os-release

echo "[zabbix] repo ($ID $VERSION_ID)"
# ubuntu -> ...+ubuntu24.04_all.deb ; debian -> ...+debian12_all.deb
DEB="zabbix-release_latest_${ZABBIX_VER}+${ID}${VERSION_ID}_all.deb"
curl -fsSLo "/tmp/$DEB" "https://repo.zabbix.com/zabbix/${ZABBIX_VER}/${ID}/pool/main/z/zabbix-release/$DEB"
dpkg -i "/tmp/$DEB"
apt-get update -q

echo "[zabbix] csomagok"
apt-get install -y -q zabbix-server-mysql zabbix-frontend-php zabbix-apache-conf \
  zabbix-sql-scripts zabbix-agent zabbix-get mysql-server locales
[ -f /etc/locale.gen ] && sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen en_US.UTF-8 >/dev/null 2>&1 || locale-gen >/dev/null
systemctl enable --now mysql

if ! mysql -uroot -e 'use zabbix' 2>/dev/null; then
  echo "[zabbix] adatbázis"
  mysql -uroot <<SQL
create database zabbix character set utf8mb4 collate utf8mb4_bin;
create user zabbix@localhost identified by '${PASS}';
grant all privileges on zabbix.* to zabbix@localhost;
set global log_bin_trust_function_creators = 1;
SQL
  echo "[zabbix] séma importálása (1-3 perc)"
  SQLGZ=$(dpkg -L zabbix-sql-scripts | grep 'mysql/server.sql.gz$')
  zcat "$SQLGZ" | mysql --default-character-set=utf8mb4 -uzabbix -p"${PASS}" zabbix
  mysql -uroot -e 'set global log_bin_trust_function_creators = 0;'
fi

echo "[zabbix] konfig"
sed -i "s/^# DBPassword=.*/DBPassword=${PASS}/; s/^DBPassword=.*/DBPassword=${PASS}/" /etc/zabbix/zabbix_server.conf

# A frontend telepítő varázsló kihagyása: a csomag saját példafájljából, jelszóval kitöltve.
# (Ha a webes felület hibát ír: rm /etc/zabbix/web/zabbix.conf.php, és végigmész a varázslón.)
EXAMPLE=$(find /usr/share/zabbix -name zabbix.conf.php.example | head -1)
if [ -n "$EXAMPLE" ] && [ ! -f /etc/zabbix/web/zabbix.conf.php ]; then
  cp "$EXAMPLE" /etc/zabbix/web/zabbix.conf.php
  sed -i "s/^\$DB\['PASSWORD'\].*/\$DB['PASSWORD'] = '${PASS}';/" /etc/zabbix/web/zabbix.conf.php
fi
if [ -f /etc/zabbix/web/zabbix.conf.php ]; then
  chown www-data:www-data /etc/zabbix/web/zabbix.conf.php
  chmod 640 /etc/zabbix/web/zabbix.conf.php
fi

systemctl restart zabbix-server zabbix-agent apache2
systemctl enable zabbix-server zabbix-agent apache2
sleep 3
systemctl is-active zabbix-server >/dev/null && echo "[zabbix] OK – http://$(hostname -I | awk '{print $1}')/zabbix  (Admin / zabbix)" \
  || { echo "[zabbix] HIBA: journalctl -u zabbix-server; tail /var/log/zabbix/zabbix_server.log"; exit 1; }
