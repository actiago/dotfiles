#!/usr/bin/env bash
#
# sysmon.sh - CPU, memory and disk usage for the tmux status line.
#
#   sysmon.sh cpu  [normal_fg] [warn_fg] [crit_fg]
#   sysmon.sh mem  [normal_fg] [warn_fg] [crit_fg]
#   sysmon.sh disk <path|mountpoint> [normal_fg] [warn_fg] [crit_fg]
#
# Prints "NN%" for the requested meter. When the colours are given the value is
# wrapped in tmux style sequences, then returned to `normal_fg` so the
# surrounding status module keeps its own colours.
#
# Thresholds: cpu and memory turn `warn_fg` at 60% and `crit_fg` at 85%; disks
# turn at 80% and 90% (a full disk is a problem earlier than a busy cpu).
#
# Sources: on Linux /proc/stat and /proc/meminfo, plus df(1) for disks. CPU usage
# is the delta between two samples, so the value covers the whole status refresh
# interval (set -g status-interval) instead of being a single snapshot.

set -u

# State file for the previous cpu sample: the default runtime dir, or a
# per-user temp dir when that one is not writable (empty means "no cache", the
# cpu value is then measured from two samples taken in a row).
state_dir=""
for dir in "${XDG_RUNTIME_DIR:-}" "${TMPDIR:-/tmp}"; do
  [ -n "$dir" ] || continue
  if mkdir -p "$dir/tmux-sysmon" 2>/dev/null && [ -w "$dir/tmux-sysmon" ]; then
    state_dir="$dir/tmux-sysmon"
    break
  fi
done

# --- cpu ---------------------------------------------------------------------

# Prints "<idle> <total>" in jiffies: idle is idle+iowait, total sums all the
# cpu time fields (guest time is already included in user/nice, so it is not
# added again).
cpu_sample_linux() {
  awk '/^cpu /{ idle = $5 + $6; total = 0; for (i = 2; i <= 8; i++) total += $i; print idle, total; exit }' /proc/stat
}

cpu_linux() {
  local state="" now idle total prev_idle="" prev_total=0

  [ -n "$state_dir" ] && state="$state_dir/cpu"

  now="$(cpu_sample_linux)" || return 1
  [ -n "$now" ] || return 1
  idle="${now% *}"
  total="${now#* }"

  if [ -n "$state" ] && [ -r "$state" ]; then
    read -r prev_idle prev_total < "$state"
  fi
  [ -n "$state" ] && printf '%s %s\n' "$idle" "$total" 2>/dev/null > "$state"

  # No usable previous sample: take a second one a moment later.
  if [ -z "$prev_idle" ] || [ "$total" -le "$prev_total" ]; then
    prev_idle="$idle"
    prev_total="$total"
    sleep 0.2
    now="$(cpu_sample_linux)" || return 1
    idle="${now% *}"
    total="${now#* }"
  fi

  [ "$total" -gt "$prev_total" ] || { echo 0; return 0; }
  awk -v idle="$((idle - prev_idle))" -v total="$((total - prev_total))" 'BEGIN { printf "%d", 100 * (total - idle) / total }'
}

cpu_darwin() {
  top -l 2 -n 0 -s 1 2>/dev/null |
    awk '/CPU usage/ { line = $0 } END {
           if (line ~ /idle/) {
             sub(/.*, /, "", line); sub(/%.*/, "", line); printf "%d", 100 - line
           } else {
             printf "%d", 0
           }
         }'
}

cpu_value() {
  case "$(uname -s)" in
  Darwin) cpu_darwin ;;
  *) cpu_linux ;;
  esac
}

# --- memory ------------------------------------------------------------------

# Used = total - available, i.e. what applications actually hold; reclaimable
# page cache is not counted as used (unlike free(1)'s "used" column).
mem_linux() {
  awk '/^MemTotal:/{ total = $2 }
       /^MemAvailable:/{ avail = $2 }
       END { if (total && avail != "") printf "%d", 100 * (total - avail) / total; else printf "" }' /proc/meminfo
}

mem_linux_fallback() {
  free -k 2>/dev/null | awk '$1 == "Mem:" { printf "%d", 100 * $3 / $2 }'
}

mem_darwin() {
  # "Pages wired down" + "Pages active" + "Pages occupied by compressor" over
  # all pages; vm_stat reports page counts, so only their ratio matters.
  vm_stat 2>/dev/null | awk '
    /Pages wired down/            { used += $4 }
    /Pages active/                { used += $3 }
    /Pages occupied by compressor/{ used += $5 }
    /Pages free/                  { free += $3 }
    /Pages inactive/              { inactive += $3 }
    END { if (used + free + inactive > 0) printf "%d", 100 * used / (used + free + inactive) }'
}

mem_value() {
  local value
  case "$(uname -s)" in
  Darwin) mem_darwin ;;
  *)
    value="$(mem_linux)"
    [ -n "$value" ] || value="$(mem_linux_fallback)"
    printf '%s' "$value"
    ;;
  esac
}

# --- disk --------------------------------------------------------------------

# Used percentage of the filesystem holding <path>. `df -P` keeps the POSIX
# column layout (one line per filesystem, capacity always in column 5) whatever
# the device name looks like.
disk_value() {
  local path="${1:-/}"
  [ -e "$path" ] || path="$(dirname "$path")"

  df -P "$path" 2>/dev/null |
    awk 'NR == 2 { gsub(/%/, "", $5); printf "%d", $5 }'
}

# --- output ------------------------------------------------------------------

# emit <value> [normal_fg] [warn_fg] [crit_fg] <warn_at> <crit_at>
emit() {
  local value="$1" normal="${2:-}" warn="${3:-}" crit="${4:-}" color=""
  local warn_at="${5:-0}" crit_at="${6:-0}"

  if [ -n "$value" ]; then
    if [ -n "$crit" ] && [ "$value" -ge "$crit_at" ]; then
      color="$crit"
    elif [ -n "$warn" ] && [ "$value" -ge "$warn_at" ]; then
      color="$warn"
    else
      color="$normal"
    fi

    if [ -n "$color" ]; then
      printf '#[fg=%s]%s%%' "$color" "$value"
      [ -n "$normal" ] && printf '#[fg=%s]' "$normal"
    else
      printf '%s%%' "$value"
    fi
  fi
}

case "${1:-}" in
cpu) emit "$(cpu_value)" "${2:-}" "${3:-}" "${4:-}" 60 85 ;;
mem | ram) emit "$(mem_value)" "${2:-}" "${3:-}" "${4:-}" 60 85 ;;
disk) emit "$(disk_value "${2:-/}")" "${3:-}" "${4:-}" "${5:-}" 80 90 ;;
*)
  echo "usage: ${0##*/} {cpu|mem|disk} [path] [normal_fg] [warn_fg] [crit_fg]" >&2
  exit 2
  ;;
esac
