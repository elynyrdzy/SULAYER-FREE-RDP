FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    PORT=8080 \
    REMOTE_USER=sulayer \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        dbus \
        dbus-x11 \
        earlyoom \
        gettext-base \
        librsvg2-common \
        nginx \
        procps \
        sudo \
        supervisor \
        xfce4 \
        mousepad \
        xfce4-taskmanager \
        xfce4-terminal \
        xorg \
        xorgxrdp \
        xrdp \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --home-dir /workspace --create-home --shell /bin/bash sulayer \
    && usermod -aG sudo sulayer \
    && adduser xrdp ssl-cert \
    && mkdir -p \
        /run/dbus \
        /run/nginx \
        /run/xrdp \
        /var/log/supervisor \
        /workspace/.config \
    && chown -R sulayer:sulayer /workspace \
    && chmod 1777 /tmp

COPY start.sh /usr/local/bin/start.sh
COPY startwm.sh /etc/xrdp/startwm.sh
COPY memory-guard.sh /usr/local/bin/memory-guard.sh
COPY chromium-lowmem /usr/local/bin/chromium
COPY supervisord.conf /etc/supervisor/conf.d/sulayer.conf
COPY nginx.conf /etc/nginx/nginx.conf.template
COPY xfwm4.xml xfce4-session.xml xfce4-panel.xml /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/

RUN chmod 0755 \
        /usr/local/bin/start.sh \
        /usr/local/bin/memory-guard.sh \
        /usr/local/bin/chromium \
        /etc/xrdp/startwm.sh \
    && rm -f /etc/xdg/autostart/xfce4-notifyd.desktop \
        /etc/xdg/autostart/xscreensaver.desktop \
        /etc/xdg/autostart/xfce4-clipman-plugin-autostart.desktop \
    && sed -i 's/^#\?KillDisconnected=.*/KillDisconnected=false/' /etc/xrdp/sesman.ini \
    && sed -i 's/^#\?DisconnectedTimeLimit=.*/DisconnectedTimeLimit=0/' /etc/xrdp/sesman.ini \
    && sed -i 's/^#\?IdleTimeLimit=.*/IdleTimeLimit=0/' /etc/xrdp/sesman.ini \
    && sed -i 's/^max_bpp=.*/max_bpp=16/' /etc/xrdp/xrdp.ini

EXPOSE 8080 3389

STOPSIGNAL SIGTERM

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD curl --fail --silent "http://127.0.0.1:${PORT}/health" || exit 1

CMD ["/usr/local/bin/start.sh"]
