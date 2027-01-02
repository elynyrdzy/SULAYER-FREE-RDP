#!/usr/bin/env bash
set -Eeuo pipefail

REMOTE_USER="${REMOTE_USER:-sulayer}"
HOME_DIR="/workspace"
PORT="${PORT:-8080}"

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

printf '%s:%s\n' "$REMOTE_USER" "$REMOTE_PASSWORD" | chpasswd
unset REMOTE_PASSWORD

# /workspace ada di disk container (besar). Pasang volume Railway di sini jika butuh data tetap.
cp -r --update=none /etc/skel/. "${HOME_DIR}/"
# Simpan riwayat terminal setiap perintah, agar tidak hilang saat restart.
grep -q 'history -a' "${HOME_DIR}/.bashrc" \
    || echo 'PROMPT_COMMAND="history -a${PROMPT_COMMAND:+; $PROMPT_COMMAND}"' >> "${HOME_DIR}/.bashrc"

mkdir -p "${HOME_DIR}/.config"

# Profil Firefox hemat RAM: batasi proses konten dan matikan akselerasi grafis.
FIREFOX_DIR="${HOME_DIR}/.mozilla/firefox"
mkdir -p "$FIREFOX_DIR"
if [ ! -f "$FIREFOX_DIR/profiles.ini" ]; then
    mkdir -p "$FIREFOX_DIR/sulayer.default-release"
    printf '%s\n' \
        '[Profile0]' \
        'Name=default-release' \
        'IsRelative=1' \
        'Path=sulayer.default-release' \
        'Default=1' \
        '[General]' \
        'StartWithLastProfile=1' \
        'Version=2' > "$FIREFOX_DIR/profiles.ini"
fi
for profile in "$FIREFOX_DIR"/*/; do
    [ -d "$profile" ] || continue
    cat > "${profile}user.js" <<'PREFS'
// Batas hemat RAM: ditulis ulang setiap start.
user_pref("dom.ipc.processCount", 2);
user_pref("dom.ipc.processCount.webIsolated", 1);
user_pref("fission.autostart", false);
user_pref("layers.acceleration.disabled", true);
user_pref("media.hardware-video-decoding.enabled", false);
PREFS
done

chown -R "${REMOTE_USER}:${REMOTE_USER}" "${HOME_DIR}"

mkdir -p /run/dbus /run/nginx /run/xrdp /tmp/.X11-unix /var/log/supervisor
chmod 1777 /tmp /tmp/.X11-unix
dbus-uuidgen --ensure=/etc/machine-id
/bin/sh /usr/share/xrdp/socksetup
rm -f /run/dbus/pid /run/xrdp/*.pid

export PORT REMOTE_USER
envsubst '${PORT}' < /etc/nginx/nginx.conf.template > /etc/nginx/nginx.conf
nginx -t

cat <<INFO
============================================================
SULAYER RDP is starting
Health internal port  : ${PORT}
RDP internal port     : 3389
Linux/RDP username    : ${REMOTE_USER}
Home directory        : ${HOME_DIR}
============================================================
INFO

exec /usr/bin/supervisord -n -c /etc/supervisor/supervisord.conf
