# RDP gratis di Oracle Cloud Always Free

1. Buat akun di https://www.oracle.com/cloud/free/
2. Compute > Instances > Create instance: image **Ubuntu 24.04**, shape **VM.Standard.A1.Flex** (2 OCPU, 12 GB), aktifkan public IPv4.
3. Di "cloud-init script", tempel isi `setup-rdp.sh` dan ganti `GANTI_PASSWORD_INI`.
4. Networking > VCN > Security List > Add Ingress Rule: source `0.0.0.0/0`, TCP, destination port `3389`.
5. Tunggu sekitar 10-15 menit, lalu di Windows App: PC name = IP publik, user `sulayer`, Gateway none.

Jika gagal, lihat `/var/log/setup-rdp.log` di server.
