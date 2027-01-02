#!/usr/bin/env bash
# Pantau batas memori container (cgroup v2). Saat memori mendekati batas
# DAN container tertekan (memory.pressure), hentikan satu proses browser
# terbesar agar desktop tetap hidup. earlyoom membaca /proc/meminfo milik
# host, jadi tidak melihat batas cgroup.
#
# Tidak membunuh apa pun saat memory.current masih jauh di bawah batas.
set -u

LIMIT_FILE=/sys/fs/cgroup/memory.max
CURRENT_FILE=/sys/fs/cgroup/memory.current
PRESSURE_FILE=/sys/fs/cgroup/memory.pressure
# Persen pemakaian memory.current terhadap batas sebelum boleh bertindak.
THRESHOLD="${MEMORY_GUARD_PERCENT:-95}"
# Nilai minimum PSI "some avg10" (persen waktu ada proses tertahan).
PRESSURE_MIN="${MEMORY_GUARD_PRESSURE:-20}"
# Tanpa file PSI, hanya bertindak di ambang sangat tinggi.
THRESHOLD_NO_PSI="${MEMORY_GUARD_PERCENT_NO_PSI:-98}"
INTERVAL="${MEMORY_GUARD_INTERVAL:-5}"
COOLDOWN="${MEMORY_GUARD_COOLDOWN:-30}"
# Nama proses (comm, maks. 15 karakter) yang boleh dihentikan lebih dulu.
VICTIM_RE='^(firefox|firefox-bin|chrome|chromium|chromium-browse|Web Content|Isolated Web Co|Privileged Cont|RDD Process|Socket Process|Utility Process)$'

log() { printf '[memory-guard] %s\n' "$*" >&2; }

last_kill=0
log "mulai (ambang ${THRESHOLD}%, tekanan ${PRESSURE_MIN}%)"
while true; do
    sleep "$INTERVAL"
    [ -r "$LIMIT_FILE" ] && [ -r "$CURRENT_FILE" ] || continue
    limit=$(<"$LIMIT_FILE")
    [[ "$limit" =~ ^[0-9]+$ ]] && [ "$limit" -gt 0 ] || continue
    current=$(<"$CURRENT_FILE")
    [[ "$current" =~ ^[0-9]+$ ]] || continue

    percent=$(( current * 100 / limit ))
    [ "$percent" -ge "$THRESHOLD" ] || continue

    # Saat memory.current tinggi, sebagian besar bisa berisi cache yang bisa
    # dibuang kernel. Tunggu sampai memory.pressure menunjukkan tekanan nyata.
    if [ -r "$PRESSURE_FILE" ]; then
        psi_some=$(awk '
            /^some / {
                for (i = 1; i <= NF; i++) {
                    if ($i ~ /^avg10=/) {
                        sub(/^avg10=/, "", $i)
                        print $i
                        exit
                    }
                }
            }' "$PRESSURE_FILE")
        if [ -n "$psi_some" ]; then
            if ! awk -v p="$psi_some" -v t="$PRESSURE_MIN" 'BEGIN { exit !(p >= t) }'; then
                continue
            fi
        else
            [ "$percent" -ge "$THRESHOLD_NO_PSI" ] || continue
        fi
    else
        [ "$percent" -ge "$THRESHOLD_NO_PSI" ] || continue
    fi

    now=$(date +%s)
    [ $(( now - last_kill )) -ge "$COOLDOWN" ] || continue

    victim_pid=$(ps -eo pid=,rss=,comm= | awk -v re="$VICTIM_RE" '
        {
            comm = $0
            sub(/^[[:space:]]*[0-9]+[[:space:]]+[0-9]+[[:space:]]+/, "", comm)
            if (comm ~ re) print $2, $1
        }' | sort -rn | head -n1 | awk '{print $2}')
    [ -n "${victim_pid:-}" ] || continue

    victim_name=$(ps -o comm= -p "$victim_pid" 2>/dev/null || true)
    log "memory.current ${percent}% dari batas, tekanan avg10=${psi_some:-n/a}; hentikan ${victim_name} (PID ${victim_pid})"
    kill -TERM "$victim_pid" 2>/dev/null || true
    last_kill=$now
done
