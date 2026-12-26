# DejaDup local cache cleanup, ported from the ad-hoc deja-dup-cache-clean
# tool. Free-space priority: an in-progress backup is KILLED by default
# (e.g. stalled on dead Wi-Fi while you're rushing out). Killing duplicity
# mid-run is safe: the next run detects the partial volumes and redoes that
# backup, and the stale lockfile lives inside the cache dir, so it gets
# purged with it. Config option wait=true switches to the polite path
# (let a running backup finish first); restart=false leaves the monitor
# stopped afterwards.
#
# As of version 44, DejaDup on PureOS consists of:
#   - deja-dup-monitor           scheduler, autostarted at login (transient
#                                app-gnome-...scope, or the generated
#                                app-org.gnome.DejaDup.Monitor@autostart.service)
#   - deja-dup --backup --auto   long-lived worker owning org.gnome.DejaDup on
#                                the session bus; lives in the monitor's scope
#   - duplicity                  backend, only present while a backup actually
#                                runs; holds $CACHE/<hash>/lockfile while busy
#
# The cache (~/.cache/deja-dup) is purely local duplicity metadata. Deleting
# it never touches the backups themselves; the next run re-fetches metadata
# from the backup destination (one-time slower). Stale duplicity-*-tempdir
# staging dirs from killed runs are purged too.

# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/helpers.bash"
# shellcheck source=libexec/config.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/config.bash"

__DEJA_DUP_MONITOR_SERVICE='app-org.gnome.DejaDup.Monitor@autostart.service'
# Matches the real processes only, never this tool's own command line.
__DEJA_DUP_PROC_RE='(^|/)(deja-dup-monitor( |$)|deja-dup --|duplicity( |$))'
__DEJA_DUP_UNIT_GLOBS=(
  'app-gnome-org.gnome.DejaDup*.scope'
  'app-org.gnome.DejaDup*@autostart.service'
  'app-dbus*org.gnome.DejaDup.slice'
)

# Whether a staging dir belongs to us. A one-line seam so tests can
# simulate foreign ownership without root.
function __deja_dup_staging_owned {
  [[ -O "$1" ]]
}

# Gate: the local cache exists, or at least one of our own stale staging
# dirs is around. No cache and no staging dirs means nothing to debloat.
function __mod_deja_dup_available {
  [[ -d "${__CACHE_DIR}/deja-dup" ]] && return 0
  local d
  for d in "${__STAGING_DIR}"/duplicity-*-tempdir; do
    [[ -d "${d}" ]] && __deja_dup_staging_owned "${d}" && return 0
  done
  return 1
}

# True iff a backup is actually in progress (not just the idle monitor/worker).
function __deja_dup_backup_active {
  pgrep -f '(^|/)duplicity( |$)' > /dev/null 2>&1 && return 0
  local lf
  for lf in "${__CACHE_DIR}"/deja-dup/*/lockfile; do
    [[ -e "${lf}" ]] && return 0
  done
  return 1
}

# Default path: SIGKILL everything, then reap the units. Fast and predictable
# even when duplicity is wedged on a dead network connection.
function __deja_dup_kill {
  if __deja_dup_backup_active; then
    __log 'backup in progress — killing it (free-space priority)'
  fi
  __log 'killing DejaDup units (SIGKILL)'
  systemctl --user kill --signal=SIGKILL "${__DEJA_DUP_UNIT_GLOBS[@]}" 2> /dev/null || true
  systemctl --user stop "${__DEJA_DUP_UNIT_GLOBS[@]}"
  # Anything alive outside those units (e.g. a manual `deja-dup --backup`
  # in a terminal) gets killed too — space priority, no exceptions.
  local procs
  procs="$(pgrep -af "${__DEJA_DUP_PROC_RE}" || true)"
  if [[ -n "${procs}" ]]; then
    __log 'killing leftover processes outside the units:'
    printf '%s\n' "${procs}"
    pkill -9 -f "${__DEJA_DUP_PROC_RE}" || true
    sleep 1
  fi
  if pgrep -f "${__DEJA_DUP_PROC_RE}" > /dev/null 2>&1; then
    __log 'ERROR: processes still alive; cache NOT deleted:'
    pgrep -af "${__DEJA_DUP_PROC_RE}" || true
    return 1
  fi
}

# Polite path (config wait=true): caller has waited for the backup to
# finish; SIGTERM stop is synchronous, so nothing can touch the cache
# afterwards.
function __deja_dup_stop {
  __log 'stopping DejaDup units'
  systemctl --user stop "${__DEJA_DUP_UNIT_GLOBS[@]}"
}

function __deja_dup_wait_for_backup {
  __deja_dup_backup_active || return 0
  __log 'backup in progress — waiting for it to finish (config wait=true; Ctrl-C aborts)'
  local n=0
  while __deja_dup_backup_active; do
    sleep 15
    n=$((n + 1))
    if (( n % 4 == 0 )); then
      __log 'still waiting for backup to finish...'
    fi
  done
  __log 'backup finished'
}

function __deja_dup_clean_cache {
  local cache="${__CACHE_DIR}/deja-dup" d sz
  if [[ -d "${cache}" ]]; then
    sz="$(du -sm -- "${cache}" | cut -f1)"
    __log "deleting cache (${sz} MiB): ${cache}"
    rm -rf -- "${cache}"
    __FREED_MIB=$(( ${__FREED_MIB:-0} + sz ))
  else
    __log 'cache already absent'
  fi
  # Stale duplicity staging dirs (can be gigabytes after a killed run).
  # Only touch our own, and only with no duplicity alive (verified).
  for d in "${__STAGING_DIR}"/duplicity-*-tempdir; do
    [[ -d "${d}" ]] || continue
    if __deja_dup_staging_owned "${d}"; then
      sz="$(du -sm -- "${d}" | cut -f1)"
      __log "removing stale staging dir (${sz} MiB): ${d}"
      rm -rf -- "${d}"
      __FREED_MIB=$(( ${__FREED_MIB:-0} + sz ))
    else
      __log "skipping foreign staging dir: ${d}"
    fi
  done
}

function __deja_dup_start_monitor {
  if pgrep -f '(^|/)deja-dup-monitor( |$)' > /dev/null 2>&1; then
    __log 'monitor already running'
    return 0
  fi
  __log 'starting monitor'
  if ! systemctl --user start "${__DEJA_DUP_MONITOR_SERVICE}" 2> /dev/null; then
    __log 'service start failed, falling back to gtk-launch'
    gtk-launch org.gnome.DejaDup.Monitor
  fi
  sleep 2
  if pgrep -f '(^|/)deja-dup-monitor( |$)' > /dev/null 2>&1; then
    __log 'monitor is running again'
  else
    __log 'ERROR: monitor did not come up'
    return 1
  fi
}

function __mod_deja_dup_run {
  local wait restart
  wait="$(__config_bool deja-dup wait false)"
  restart="$(__config_bool deja-dup restart true)"
  if [[ "${wait}" == true ]]; then
    __deja_dup_wait_for_backup
    __deja_dup_stop
  else
    __deja_dup_kill || return 1
  fi
  # In polite mode a lockfile here means a backup got caught mid-run despite
  # the wait (tiny race window). Leave the cache alone and let the monitor
  # resume. In kill mode a lockfile is expected — it gets purged with the
  # cache.
  if [[ "${wait}" == true ]] && __deja_dup_backup_active; then
    __log 'ERROR: backup was interrupted mid-run (lockfile present); cache NOT deleted'
    __deja_dup_start_monitor || true
    return 1
  fi
  __deja_dup_clean_cache
  if [[ "${restart}" == true ]]; then
    __deja_dup_start_monitor
  else
    __log 'monitor left stopped (config restart=false); restart it with: gtk-launch org.gnome.DejaDup.Monitor'
  fi
}

export -f __mod_deja_dup_available __deja_dup_staging_owned __deja_dup_backup_active \
  __deja_dup_kill __deja_dup_stop __deja_dup_wait_for_backup __deja_dup_clean_cache \
  __deja_dup_start_monitor __mod_deja_dup_run
