#!/usr/bin/env bash
# checks cpu, memory, disk, process count and logs an alert if over limit
# usage: ./system_health_monitor.sh   or   ./system_health_monitor.sh --watch 60

CPU_THRESHOLD=${CPU_THRESHOLD:-80}
MEM_THRESHOLD=${MEM_THRESHOLD:-80}
DISK_THRESHOLD=${DISK_THRESHOLD:-80}
PROC_THRESHOLD=${PROC_THRESHOLD:-300}
LOG_FILE=${LOG_FILE:-./system_health.log}

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

cpu_usage() {
    read -r _ u1 n1 s1 i1 w1 x1 y1 z1 _ < /proc/stat
    sleep 1
    read -r _ u2 n2 s2 i2 w2 x2 y2 z2 _ < /proc/stat
    idle=$(( (i2 + w2) - (i1 + w1) ))
    total=$(( (u2+n2+s2+i2+w2+x2+y2+z2) - (u1+n1+s1+i1+w1+x1+y1+z1) ))
    echo $(( 100 * (total - idle) / total ))
}

mem_usage() {
    free | awk '/^Mem:/ { printf "%d", ($2 - $7) * 100 / $2 }'
}

check() {
    if [ "$2" -gt "$3" ]; then
        log "ALERT: $1 is $2$4 (limit $3$4)"
        return 1
    fi
    log "OK:    $1 is $2$4"
}

run_checks() {
    alerts=0
    log "---- health check on $(hostname) ----"

    check "CPU usage" "$(cpu_usage)" "$CPU_THRESHOLD" "%" || alerts=$((alerts+1))
    check "Memory usage" "$(mem_usage)" "$MEM_THRESHOLD" "%" || alerts=$((alerts+1))

    while read -r mount pct; do
        check "Disk usage ($mount)" "${pct%\%}" "$DISK_THRESHOLD" "%" || alerts=$((alerts+1))
    done < <(df -P -x tmpfs -x devtmpfs -x overlay -x squashfs 2>/dev/null | awk 'NR>1 {print $6, $5}')

    check "Running processes" "$(ps -e --no-headers | wc -l)" "$PROC_THRESHOLD" "" || alerts=$((alerts+1))

    log "top 5 by cpu:"
    ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -6 | tee -a "$LOG_FILE"

    if [ "$alerts" -eq 0 ]; then
        log "RESULT: system healthy"
    else
        log "RESULT: $alerts alert(s)"
    fi
    return "$alerts"
}

if [ "$1" = "--watch" ]; then
    while true; do run_checks; sleep "${2:-60}"; done
else
    run_checks
fi
