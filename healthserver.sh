#!/bin/bash
set -euo pipefail
PATH=/usr/sbin:/usr/bin:/sbin:/bin

# ------------------------------
# healthserver.sh
# Logs to /var/log/server_health.log + sends Telegram alerts
# ------------------------------

# --- Telegram Bot Config (fill these) ---
TELEGRAM_BOT_TOKEN="8246613660:AAEhZN7DaDlcrKwjGz3vz44NxHl0ec5Zu5U"
TELEGRAM_CHAT_ID="5732860618"

# --- Thresholds (env-overridable) ---
CPU_THRESHOLD=${CPU_THRESHOLD:-80}     # %
MEM_THRESHOLD=${MEM_THRESHOLD:-80}     # %
DISK_MOUNT=${DISK_MOUNT:-/}            # filesystem to check
DISK_THRESHOLD=${DISK_THRESHOLD:-85}   # %
LOAD_THRESHOLD=${LOAD_THRESHOLD:-5}    # 1-min load
PING_TARGET=${PING_TARGET:-8.8.8.8}    # network check target

# --- Log file ---
LOG_FILE="/var/log/server_health.log"

DATE="$(date '+%Y-%m-%d %H:%M:%S')"
HOST="$(hostname)"

# ---------- Functions ----------
get_memory_usage() {
  # integer percent used
  free | awk '/Mem:/ {printf("%d", ($3/$2)*100)}'
}

get_disk_usage() {
  # integer percent used for chosen mount
  df -P "$DISK_MOUNT" | awk 'NR==2 {gsub(/%/,"",$5); print $5}'
}

send_telegram() {
  local text="$1"
  curl -sS -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
    --data-urlencode "chat_id=${TELEGRAM_CHAT_ID}" \
    --data-urlencode "text=${text}" >/dev/null
}

log_message() {
  mkdir -p "$(dirname "$LOG_FILE")"
  echo "$DATE | $HOST | CPU:${CPU_USAGE}% MEM:${MEM_USAGE}% DISK(${DISK_MOUNT}):${DISK_USAGE}% LOAD:${LOAD_AVG} NET:${NET_STATUS}" >> "$LOG_FILE"
}

# --- Test mode: send a dummy alert and exit ---
if [[ "${1:-}" == "--test" ]]; then
  MSG="🔥 TEST ALERT from ${HOST} at $(date '+%Y-%m-%d %H:%M:%S')"
  send_telegram "$MSG"
  echo "✅ Test alert sent."
  exit 0
fi

# ---------- Metrics (hardened, integers, fallbacks) ----------

# CPU usage (100 - idle) via top; fallback to /proc/stat if blank
CPU_USAGE="$(
  LC_ALL=C top -bn1 2>/dev/null | awk -F',' '/Cpu\(s\)/{
    gsub(/[[:space:]]+/," ");
    idle=$4; sub(/ id.*/,"",idle);
    split(idle,a," "); 
    print int(100 - a[1])
  }'
)"
if [[ -z "${CPU_USAGE}" ]]; then
  # /proc/stat fallback: short sample
  read -r _ u1 n1 s1 i1 _ < /proc/stat
  sleep 0.2
  read -r _ u2 n2 s2 i2 _ < /proc/stat
  idle=$((i2 - i1)); total=$(((u2-u1)+(n2-n1)+(s2-s1)+idle))
  CPU_USAGE=$(( (100 * (total - idle)) / total ))
fi

# Memory & Disk
MEM_USAGE="$(get_memory_usage)"
DISK_USAGE="$(get_disk_usage)"

# 1-min load, floored to int
LOAD_AVG="$(awk '{print int($1)}' /proc/loadavg)"

# Network check
if ping -c 2 -W 2 "$PING_TARGET" >/dev/null 2>&1; then
  NET_STATUS="OK"
else
  NET_STATUS="DOWN"
fi

# --- Debug mode: print readings and exit ---
if [[ "${1:-}" == "--debug" ]]; then
  echo "DATE=${DATE}  HOST=${HOST}"
  echo "CPU_USAGE=${CPU_USAGE}  (thr ${CPU_THRESHOLD})"
  echo "MEM_USAGE=${MEM_USAGE}  (thr ${MEM_THRESHOLD})"
  echo "DISK_USAGE(${DISK_MOUNT})=${DISK_USAGE}  (thr ${DISK_THRESHOLD})"
  echo "LOAD_AVG=${LOAD_AVG}  (thr ${LOAD_THRESHOLD})"
  echo "NET_STATUS=${NET_STATUS} (ping ${PING_TARGET})"
  exit 0
fi

# ---------- Decide alerts ----------
alerts=()
[[ "$CPU_USAGE"  -gt "$CPU_THRESHOLD"   ]] && alerts+=("CPU ${CPU_USAGE}% > ${CPU_THRESHOLD}%")
[[ "$MEM_USAGE"  -gt "$MEM_THRESHOLD"   ]] && alerts+=("MEM ${MEM_USAGE}% > ${MEM_THRESHOLD}%")
[[ "$DISK_USAGE" -gt "$DISK_THRESHOLD"  ]] && alerts+=("DISK ${DISK_MOUNT} ${DISK_USAGE}% > ${DISK_THRESHOLD}%")
[[ "$LOAD_AVG"   -gt "$LOAD_THRESHOLD"  ]] && alerts+=("LOAD ${LOAD_AVG} > ${LOAD_THRESHOLD}")
[[ "$NET_STATUS" = "DOWN"               ]] && alerts+=("NET DOWN to ${PING_TARGET}")

# ---------- Run ----------
log_message

if (( ${#alerts[@]} )); then
  MSG="Server Health Alert on ${HOST}
Time: ${DATE}
CPU: ${CPU_USAGE}% (thr ${CPU_THRESHOLD}%)
MEM: ${MEM_USAGE}% (thr ${MEM_THRESHOLD}%)
DISK ${DISK_MOUNT}: ${DISK_USAGE}% (thr ${DISK_THRESHOLD}%)
LOAD: ${LOAD_AVG} (thr ${LOAD_THRESHOLD})
NET: ${NET_STATUS} (ping ${PING_TARGET})
Issues: $(IFS='; '; echo "${alerts[*]}")"
  send_telegram "$MSG"
fi
