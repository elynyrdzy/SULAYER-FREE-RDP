FROM debian:12-slim

ENV DEBIAN_FRONTEND=noninteractive \
    PORT=8080 \
    REMOTE_USER=sulayer \
    VNC_GEOMETRY=1600x900 \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        apache2-utils \
        ca-certificates \
        curl \
        dbus \
        dbus-x11 \
        gettext-base \
        nginx \
        novnc \
        procps \
        sudo \
        supervisor \
        tigervnc-standalone-server \
        tigervnc-tools \
        websockify \
        xfce4 \
        xfce4-goodies \
        xorg \
        xorgxrdp \
        xrdp \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --shell /bin/bash sulayer \
    && usermod -aG sudo sulayer \
    && adduser xrdp ssl-cert \
    && mkdir -p \
        /run/dbus \
        /run/nginx \
        /run/xrdp \
        /var/log/supervisor \
        /home/sulayer/.vnc \
    && chown -R sulayer:sulayer /home/sulayer \
    && chmod 1777 /tmp

COPY start.sh /usr/local/bin/start.sh
COPY start-vnc.sh /usr/local/bin/start-vnc.sh
COPY start-xfce-vnc.sh /usr/local/bin/start-xfce-vnc.sh
COPY startwm.sh /etc/xrdp/startwm.sh
COPY supervisord.conf /etc/supervisor/conf.d/sulayer.conf
COPY nginx.conf /etc/nginx/nginx.conf.template

RUN chmod 0755 \
        /usr/local/bin/start.sh \
        /usr/local/bin/start-vnc.sh \
        /usr/local/bin/start-xfce-vnc.sh \
        /etc/xrdp/startwm.sh \
    && sed -i 's/^port=.*/port=3389/' /etc/xrdp/xrdp.ini \
    && sed -i 's/^#\?KillDisconnected=.*/KillDisconnected=true/' /etc/xrdp/sesman.ini \
    && sed -i 's/^#\?DisconnectedTimeLimit=.*/DisconnectedTimeLimit=300/' /etc/xrdp/sesman.ini \
    && sed -i 's/^#\?IdleTimeLimit=.*/IdleTimeLimit=0/' /etc/xrdp/sesman.ini

EXPOSE 8080 3389

STOPSIGNAL SIGTERM

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD curl --fail --silent "http://127.0.0.1:${PORT}/health" || exit 1

CMD ["/usr/local/bin/start.sh"]