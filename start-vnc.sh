#!/usr/bin/env bash
set -Eeuo pipefail

export USER="${REMOTE_USER:-sulayer}"
export LOGNAME="$USER"
export HOME="/home/$USER"
export DISPLAY=:1

GEOMETRY="${VNC_GEOMETRY:-1600x900}"

mkdir -p "$HOME/.vnc" /tmp/.X11-unix
rm -f /tmp/.X1-lock /tmp/.X11-unix/X1

# VNC has no direct network authentication because it listens only on
# 127.0.0.1. Browser authentication is enforced by Nginx before noVNC and
# the WebSocket endpoint can be reached.
exec /usr/bin/tigervncserver :1 \
    -fg \
    -geometry "$GEOMETRY" \
    -depth 24 \
    -localhost yes \
    -SecurityTypes None \
    -AlwaysShared \
    -xstartup /usr/local/bin/start-xfce-vnc.sh
