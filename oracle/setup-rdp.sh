#!/bin/bash
# Pasang RDP (XFCE + xrdp) di Ubuntu 24.04, mis. Oracle Cloud Always Free.
# Tempel seluruh isi file ini ke kolom "cloud-init script" saat membuat server.
# WAJIB: ganti GANTI_PASSWORD_INI (minimal 12 karakter, tanpa tanda kutip tunggal).
set -euo pipefail
exec > >(tee -a /var/log/setup-rdp.log) 2>&1

RDP_USER=sulayer
RDP_PASSWORD='GANTI_PASSWORD_INI'

if [ "$RDP_PASSWORD" = "GANTI_PASSWORD_INI" ] || [ "${#RDP_PASSWORD}" -lt 12 ]; then
    echo "GAGAL: ganti RDP_PASSWORD dengan password minimal 12 karakter."
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    xfce4 xfce4-terminal xrdp xorgxrdp xorg dbus-x11 librsvg2-common \
    sudo curl ca-certificates fail2ban iptables

# Firefox resmi dari Mozilla (tersedia untuk ARM, tanpa snap)
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://packages.mozilla.org/apt/repo-signing-key.gpg \
    -o /etc/apt/keyrings/packages.mozilla.org.asc
echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main" \
    > /etc/apt/sources.list.d/mozilla.list
printf 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n' \
    > /etc/apt/preferences.d/mozilla
apt-get update
apt-get install -y firefox

# Tools dasar pemrograman: Python, Git, compiler, dan alat terminal
apt-get install -y --no-install-recommends \
    git wget zip unzip nano vim htop jq tmux openssh-client gnupg \
    build-essential python3 python3-pip python3-venv python3-dev

# Node.js LTS (termasuk npm) dari NodeSource, tersedia untuk ARM
curl -fsSL https://deb.nodesource.com/setup_26.x | bash -
apt-get install -y nodejs

id "$RDP_USER" >/dev/null 2>&1 || useradd -m -s /bin/bash "$RDP_USER"
usermod -aG sudo "$RDP_USER"
printf '%s:%s\n' "$RDP_USER" "$RDP_PASSWORD" | chpasswd
adduser xrdp ssl-cert

cat > /etc/xrdp/startwm.sh <<'WM'
#!/bin/sh
unset DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER XDG_RUNTIME_DIR
export XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE
exec dbus-run-session startxfce4
WM
chmod 0755 /etc/xrdp/startwm.sh

# Ringan: matikan compositing, warna 16-bit, sesi tetap hidup saat putus
install -d /etc/xdg/xfce4/xfconf/xfce-perchannel-xml
cat > /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="use_compositing" type="bool" value="false"/>
  </property>
</channel>
XML
sed -i 's/^max_bpp=.*/max_bpp=16/' /etc/xrdp/xrdp.ini
sed -i 's/^#\?KillDisconnected=.*/KillDisconnected=false/' /etc/xrdp/sesman.ini

# Swap 2 GB sebagai cadangan saat RAM penuh
if [ ! -f /swapfile ] && ! systemd-detect-virt --container --quiet; then
    fallocate -l 2G /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
    echo 'vm.swappiness=10' > /etc/sysctl.d/99-swap.conf
    sysctl -p /etc/sysctl.d/99-swap.conf
fi

# Blokir tebak-password (fail2ban membaca log xrdp)
cat > /etc/fail2ban/filter.d/xrdp-local.conf <<'F2B'
[Definition]
failregex = \[INFO \] AUTHFAIL: user=.* ip=(::ffff:)?<HOST> 
datepattern = ^\[%%Y%%m%%d-%%H:%%M:%%S\]
F2B
touch /var/log/xrdp-sesman.log
cat > /etc/fail2ban/jail.d/xrdp.conf <<'F2B'
[xrdp-local]
enabled = true
port = 3389
filter = xrdp-local
backend = polling
logpath = /var/log/xrdp-sesman.log
maxretry = 5
bantime = 1h
F2B

# Image Ubuntu dari Oracle menolak port selain SSH secara bawaan
iptables -C INPUT -p tcp --dport 3389 -j ACCEPT 2>/dev/null \
    || iptables -I INPUT -p tcp --dport 3389 -j ACCEPT
if command -v netfilter-persistent >/dev/null; then netfilter-persistent save; fi

systemctl enable xrdp fail2ban
systemctl restart xrdp fail2ban
echo "SELESAI: RDP siap di port 3389, user $RDP_USER"
