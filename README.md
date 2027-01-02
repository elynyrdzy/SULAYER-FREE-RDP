# SULAYER FREE RDP

An Ubuntu 24.04 XFCE remote desktop container designed for personal development and testing on Railway.

It supports:

- Windows Remote Desktop through XRDP and a Railway TCP Proxy
- A non-root Linux account named `sulayer`
- A password supplied through a Railway variable instead of a hardcoded credential
- Supervisor-managed XFCE, XRDP, D-Bus, and a small health-check web server
- Memory protection: `earlyoom`, a cgroup memory guard, and low-RAM browser settings
- A Railway health-check endpoint at `/health`

> Use this only for systems and Railway projects that you own or are authorized to administer. Do not use it to bypass platform limits or expose third-party systems.

## Important limitation

Railway containers may restart, sleep, or lose non-persistent filesystem data depending on the project configuration and plan. The home directory is `/workspace`, on the container disk, which is usually about 24 GB. This data is not persistent. Attach a Railway Volume at `/workspace` if you require persistent files. The volume size depends on your plan and is usually smaller than the container disk.

## Repository files

```text
.
├── Dockerfile
├── start.sh
├── startwm.sh
├── memory-guard.sh
├── chromium-lowmem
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

Optional variable:

```text
PORT=8080
```

`PORT` is normally supplied automatically by Railway. The image defaults to `8080` when it is not supplied.

Disconnected RDP sessions stay open, so apps keep running until the container restarts.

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

The web server only serves `/health`. It does not serve a desktop.

## Memory protection

- `earlyoom` stops the largest browser process when memory gets low. It prefers browsers and avoids the desktop, XRDP, Nginx, and supervisor processes.
- `memory-guard.sh` reads the container memory use and limit (cgroup v2 `memory.current` and `memory.max`). It acts only when `memory.current` is at 95% of the limit and `memory.pressure` shows real pressure (`some avg10` of 20 or more). Then it stops the largest browser process, so one tab or app does not crash the whole desktop. If `memory.pressure` is not available, it acts only at 98%. A 30-second cooldown prevents repeated kills.
- Firefox profiles get a `user.js` file that limits content processes to 2 and turns off graphics acceleration. It is written again at each start.
- `chromium` is a wrapper in `/usr/local/bin`. It runs Chromium or Chrome with `--renderer-process-limit=2 --disable-dev-shm-usage --disable-gpu`.
- Node.js is not limited.

## Local Docker test

Build:

```bash
docker build -t sulayer-free-rdp .
```

Run:

```bash
docker run --rm \
  -e REMOTE_PASSWORD='replace-with-a-strong-password' \
  -p 8080:8080 \
  -p 3389:3389 \
  --shm-size=1g \
  sulayer-free-rdp
```

Connect from Windows RDP to:

```text
localhost:3389
```

## Security design

- Root login is not enabled.
- SSH is not installed.
- No password is stored in the repository or Docker image.
- XRDP uses the non-root `sulayer` account.
- The health server only answers `/health`.
- Port 3389 is exposed only through Railway's TCP Proxy.

For a public deployment, use a long unique password and do not share the generated TCP proxy address.

## Troubleshooting

### Deployment says `REMOTE_PASSWORD` is missing

Add `REMOTE_PASSWORD` in Railway **Variables**, then redeploy.

### Windows RDP cannot connect

Confirm that:

- A Railway TCP Proxy exists for internal port `3389`.
- You are using Railway's generated public proxy port, not automatically assuming `3389`.
- The XRDP login session is set to **Xorg**.
- The username is `sulayer`.
- The password is the current `REMOTE_PASSWORD` variable.

### XRDP connects and immediately closes

Read the Railway deployment logs and look for `xrdp-sesman`, `Xorg`, PAM, or XFCE errors. A restricted hosting container may not support every XRDP/Xorg operation.

### Files disappear after redeployment

The home directory is `/workspace` on the container disk. It is large, but it is not persistent. To keep files across redeployments, attach a Railway Volume and mount it at `/workspace`. `start.sh` fixes ownership at each start. Note that the volume size depends on your plan and is usually smaller than the container disk.

## Direktori home dan penyimpanan

Direktori home user `sulayer` adalah `/workspace` di disk container. Ukurannya besar (sekitar 24 GB), tetapi datanya hilang saat redeploy atau restart. Jika butuh data tetap, pasang volume Railway di `/workspace`. Ukuran volume tergantung plan dan biasanya lebih kecil, misalnya 0.5 GB di Free/Trial dan 5 GB di Hobby. File lama yang tersimpan di volume lama (`/home/sulayer`) bisa disalin sekali dengan `cp -a /home/sulayer/. /workspace/`.

## License

MIT

---

Made for **SULAYER**.
