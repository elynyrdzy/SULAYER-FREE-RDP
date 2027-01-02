# SULAYER FREE RDP

An Ubuntu 24.04 XFCE remote desktop container designed for personal development and testing on Railway.

It supports:

- Browser desktop through noVNC over a Railway HTTPS domain
- Windows Remote Desktop through XRDP and a Railway TCP Proxy
- A non-root Linux account named `sulayer`
- Passwords supplied through Railway variables instead of hardcoded credentials
- Supervisor-managed desktop, VNC, XRDP, D-Bus, WebSocket proxy, and Nginx processes
- A Railway health-check endpoint at `/health`

> Use this only for systems and Railway projects that you own or are authorized to administer. Do not use it to bypass platform limits, expose third-party systems, or provide anonymous public remote access.

## Important limitation

The browser connection and the Windows RDP connection create separate XFCE sessions. Files saved in `/home/sulayer` are shared, but open windows are not mirrored between the two sessions.

Railway containers may restart, sleep, or lose non-persistent filesystem data depending on the project configuration and plan. Attach a Railway Volume if you require persistent files.

## Repository files

```text
.
├── Dockerfile
├── start.sh
├── start-vnc.sh
├── start-xfce-vnc.sh
├── startwm.sh
├── supervisord.conf
├── nginx.conf
├── railway.json
├── .dockerignore
└── README.md
```

## Deploy to Railway

### 1. Upload the repository

Create a new GitHub repository and upload all files from this project.

### 2. Create the Railway service

1. Open Railway.
2. Create a new project.
3. Choose **Deploy from GitHub Repo**.
4. Select this repository.

Railway will detect the root `Dockerfile` and build the image.

### 3. Add the required variable

In the Railway service, open **Variables** and add:

```text
REMOTE_PASSWORD=replace-this-with-a-long-unique-password
```

Requirements:

- At least 10 characters
- No newline characters
- Do not commit the password to GitHub

Optional variables:

```text
WEB_PASSWORD=a-separate-browser-password
VNC_GEOMETRY=1600x900
BROWSER_DESKTOP=false
```

`BROWSER_DESKTOP=false` turns off the browser desktop to save memory when you only use RDP.

Disconnected RDP sessions stay open, so apps keep running until the container restarts.

When `WEB_PASSWORD` is omitted, browser login uses `REMOTE_PASSWORD`.

`PORT` is normally supplied automatically by Railway. The image defaults to `8080` when it is not supplied.

### 4. Create the browser domain

In the Railway service:

1. Open **Settings**.
2. Find **Networking** → **Public Networking**.
3. Click **Generate Domain**.
4. Open the generated HTTPS URL.

Browser credentials:

```text
Username: sulayer
Password: WEB_PASSWORD, or REMOTE_PASSWORD when WEB_PASSWORD is not set
```

The URL redirects to noVNC and connects automatically to the internal XFCE desktop.

## Connect from Windows Remote Desktop

Railway must expose internal TCP port `3389` separately.

1. Open the Railway service.
2. Open **Settings** → **Networking**.
3. Under **TCP Proxy**, create a proxy for internal port:

```text
3389
```

4. Railway will show a generated proxy host and public port, similar to:

```text
example.proxy.rlwy.net:12345
```

5. On Windows, press `Win + R`, enter:

```text
mstsc
```

6. In **Computer**, enter the Railway TCP proxy host and port:

```text
example.proxy.rlwy.net:12345
```

7. At the XRDP login screen select **Xorg** and use:

```text
Username: sulayer
Password: REMOTE_PASSWORD
```

Do not enter the internal port `3389` directly unless Railway assigned that exact public port. Use the host and public port displayed by Railway.

## Health check

The unauthenticated health endpoint is:

```text
/health
```

A successful response is:

```text
ok
```

## Local Docker test

Build:

```bash
docker build -t sulayer-free-rdp .
```

Run:

```bash
docker run --rm \
  -e REMOTE_PASSWORD='replace-with-a-strong-password' \
  -e WEB_PASSWORD='replace-with-another-strong-password' \
  -e VNC_GEOMETRY='1600x900' \
  -p 8080:8080 \
  -p 3389:3389 \
  --shm-size=1g \
  sulayer-free-rdp
```

Open the browser desktop at:

```text
http://localhost:8080
```

Connect from Windows RDP to:

```text
localhost:3389
```

For local Docker use, `--shm-size=1g` is recommended. Railway controls the container runtime, so this flag cannot be set from the Dockerfile.

## Security design

- Root login is not enabled.
- SSH and Bore are not installed.
- No password is stored in the repository or Docker image.
- Browser access is protected by Nginx Basic Authentication.
- TigerVNC listens only on `127.0.0.1` inside the container.
- XRDP uses the non-root `sulayer` account.
- Railway terminates HTTPS for the browser domain.

For a public deployment, use a long unique password and do not share the generated URLs or TCP proxy address.

## Troubleshooting

### Deployment says `REMOTE_PASSWORD` is missing

Add `REMOTE_PASSWORD` in Railway **Variables**, then redeploy.

### Browser shows Application Failed to Respond

Confirm that Railway's generated public domain targets the service port represented by `PORT`. Check deployment logs for an Nginx configuration or process startup error.

### Browser login works but the desktop does not connect

Check the deployment logs for `vnc` and `websockify`. The expected internal chain is:

```text
Browser → Railway HTTPS → Nginx → websockify → TigerVNC :1 → XFCE
```

### Windows RDP cannot connect

Confirm that:

- A Railway TCP Proxy exists for internal port `3389`.
- You are using Railway's generated public proxy port, not automatically assuming `3389`.
- The XRDP login session is set to **Xorg**.
- The username is `sulayer`.
- The password is the current `REMOTE_PASSWORD` variable.

### XRDP connects and immediately closes

Read the Railway deployment logs and look for `xrdp-sesman`, `Xorg`, PAM, or XFCE errors. A restricted hosting container may not support every XRDP/Xorg operation even when browser noVNC works.

### Files disappear after redeployment

Attach a Railway Volume and mount it at a persistent path, such as `/home/sulayer`. Verify ownership after mounting so the `sulayer` user can write to it.

## Why Bore was removed

The original project exposed SSH through a public Bore tunnel and used a hardcoded root password. This version removes that design. Railway already supports an HTTPS public domain for the browser and an optional managed TCP Proxy for XRDP, so an additional anonymous tunnel is unnecessary.

## License

MIT

---

Made for **SULAYER**.

## Data tetap ada setelah deploy ulang

Pasang volume Railway di `/home/sulayer`. File, pengaturan desktop, dan riwayat terminal tersimpan di sana. Program yang sedang berjalan, jendela yang terbuka, dan paket yang dipasang dengan `apt` tidak ikut tersimpan.
