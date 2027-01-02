#!/usr/bin/env bash
set -Eeuo pipefail

REMOTE_USER="${REMOTE_USER:-sulayer}"
PORT="${PORT:-8080}"
VNC_GEOMETRY="${VNC_GEOMETRY:-1600x900}"

if [[ "$REMOTE_USER" != "sulayer" ]]; then
    echo "ERROR: This image currently supports REMOTE_USER=sulayer only." >&2
    exit 1
fi

if [[ -z "${REMOTE_PASSWORD:-}" ]]; then
    echo "ERROR: Set the Railway variable REMOTE_PASSWORD before deployment." >&2
    exit 1
fi

if [[ ${#REMOTE_PASSWORD} -lt 10 ]]; then
    echo "ERROR: REMOTE_PASSWORD must contain at least 10 characters." >&2
    exit 1
fi

if [[ "$REMOTE_PASSWORD" == *$'\n'* || "$REMOTE_PASSWORD" == *$'\r'* ]]; then
    echo "ERROR: REMOTE_PASSWORD cannot contain newline characters." >&2
    exit 1
fi

if [[ ! "$PORT" =~ ^[0-9]{2,5}$ ]] || (( PORT < 1 || PORT > 65535 )); then
    echo "ERROR: PORT must be a valid TCP port." >&2
    exit 1
fi

if [[ ! "$VNC_GEOMETRY" =~ ^[0-9]{3,5}x[0-9]{3,5}$ ]]; then
    echo "ERROR: VNC_GEOMETRY must look like 1600x900." >&2
    exit 1
fi

export BROWSER_DESKTOP="${BROWSER_DESKTOP:-true}"
if [[ "$BROWSER_DESKTOP" != "true" && "$BROWSER_DESKTOP" != "false" ]]; then
    echo "ERROR: BROWSER_DESKTOP must be true or false." >&2
    exit 1
fi

printf '%s:%s\n' "$REMOTE_USER" "$REMOTE_PASSWORD" | chpasswd

WEB_PASSWORD="${WEB_PASSWORD:-$REMOTE_PASSWORD}"

if [[ ${#WEB_PASSWORD} -lt 10 ]]; then
    echo "ERROR: WEB_PASSWORD must contain at least 10 characters." >&2
    exit 1
fi

if [[ "$WEB_PASSWORD" == *$'\n'* || "$WEB_PASSWORD" == *$'\r'* ]]; then
    echo "ERROR: WEB_PASSWORD cannot contain newline characters." >&2
    exit 1
fi

printf '%s\n' "$WEB_PASSWORD" | htpasswd -iBc /etc/nginx/.htpasswd "$REMOTE_USER"
chmod 0640 /etc/nginx/.htpasswd
chown root:www-data /etc/nginx/.htpasswd
unset REMOTE_PASSWORD WEB_PASSWORD

# /home/sulayer adalah volume Railway: isi awal disalin tanpa menimpa data lama.
cp -r --update=none /etc/skel/. "/home/${REMOTE_USER}/"
# Simpan riwayat terminal setiap perintah, agar tidak hilang saat restart.
grep -q 'history -a' "/home/${REMOTE_USER}/.bashrc" \
    || echo 'PROMPT_COMMAND="history -a${PROMPT_COMMAND:+; $PROMPT_COMMAND}"' >> "/home/${REMOTE_USER}/.bashrc"

cat > "/home/${REMOTE_USER}/.xsession" <<'SESSION'
#!/bin/sh
unset DBUS_SESSION_BUS_ADDRESS
unset SESSION_MANAGER
export XDG_SESSION_TYPE=x11
export XDG_CURRENT_DESKTOP=XFCE
exec dbus-run-session startxfce4
SESSION

chmod 0755 "/home/${REMOTE_USER}/.xsession"
mkdir -p "/home/${REMOTE_USER}/.vnc" "/home/${REMOTE_USER}/.config"
chown -R "${REMOTE_USER}:${REMOTE_USER}" "/home/${REMOTE_USER}"

mkdir -p /run/dbus /run/nginx /run/xrdp /tmp/.X11-unix /var/log/supervisor
chmod 1777 /tmp /tmp/.X11-unix
dbus-uuidgen --ensure=/etc/machine-id
/bin/sh /usr/share/xrdp/socksetup
rm -f /run/dbus/pid /run/xrdp/*.pid /tmp/.X1-lock /tmp/.X11-unix/X1

export PORT VNC_GEOMETRY REMOTE_USER
envsubst '${PORT}' < /etc/nginx/nginx.conf.template > /etc/nginx/nginx.conf
nginx -t

cat <<INFO
============================================================
SULAYER FREE RDP is starting
Browser internal port : ${PORT}
RDP internal port     : 3389
Linux/RDP username    : ${REMOTE_USER}
Browser username      : ${REMOTE_USER}
Desktop resolution    : ${VNC_GEOMETRY}
============================================================
INFO

exec /usr/bin/supervisord -n -c /etc/supervisor/supervisord.conf
