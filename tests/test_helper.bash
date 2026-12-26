# shellcheck shell=bash
# Common setup for the debloat test suite. Everything runs against a
# throwaway sandbox (HOME, XDG_CACHE_HOME, config, staging dir) with PATH
# shims for the service tools, so the suite works offline and regardless
# of the host's actual state.

bats_load_library bats-support
bats_load_library bats-assert

PROJECT_ROOT="$(cd -- "${BATS_TEST_DIRNAME}/.." && pwd)"
BASENAME=debloat

common_setup() {
  TEST_TMP="$(mktemp -d)"
  export TEST_TMP
  export SHIM_STATE_DIR="${TEST_TMP}"
  export HOME="${TEST_TMP}/home"
  export XDG_CACHE_HOME="${TEST_TMP}/cache"
  export XDG_CONFIG_HOME="${TEST_TMP}/config"
  export DEBLOAT_CONFIG="${XDG_CONFIG_HOME}/debloat.json"
  export DEBLOAT_TMP_DIR="${TEST_TMP}/staging"
  mkdir -p -- "${HOME}" "${XDG_CACHE_HOME}" "${XDG_CONFIG_HOME}" \
    "${DEBLOAT_TMP_DIR}" "${TEST_TMP}/bin"
  export PATH="${TEST_TMP}/bin:${PATH}"
}

common_teardown() {
  rm -rf -- "${TEST_TMP}"
}

setup() { common_setup; }
teardown() { common_teardown; }

# Source the whole framework (defines __debloat and all module functions).
load_framework() {
  # shellcheck source=libexec/debloat.bash
  source "${PROJECT_ROOT}/libexec/debloat.bash"
  __load_modules
}

# Create a cache directory with enough content that du reports >= 1 MiB.
seed_cache() { # <relative dir>
  mkdir -p -- "${XDG_CACHE_HOME}/$1"
  dd if=/dev/zero of="${XDG_CACHE_HOME}/$1/blob" bs=1M count=2 status=none
}

# Create a stale duplicity staging dir with some content.
seed_staging() { # <name>
  mkdir -p -- "${DEBLOAT_TMP_DIR}/$1"
  dd if=/dev/zero of="${DEBLOAT_TMP_DIR}/$1/blob" bs=1M count=2 status=none
}

write_config() { # stdin: JSON
  cat > "${DEBLOAT_CONFIG}"
}

# Install a PATH shim; the body comes from stdin.
make_shim() { # <name>
  cat > "${TEST_TMP}/bin/$1"
  chmod +x "${TEST_TMP}/bin/$1"
}

# Deterministic offline shims for everything the deja-dup and tracker
# modules talk to. Behavior is steered through flag files in SHIM_STATE_DIR:
#   is-enabled            content returned by `systemctl --user is-enabled`
#   duplicity-alive       pgrep reports a running duplicity
#   pgrep-limit N         duplicity disappears after N pgrep hits (0 = never)
#   monitor-alive         pgrep reports a running deja-dup-monitor
#   start-fails           `systemctl --user start` fails (gtk-launch fallback)
#   stop-creates-lockfile `systemctl --user stop` leaves a lockfile behind
install_service_shims() {
  make_shim systemctl <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "${SHIM_STATE_DIR}/systemctl-calls"
# Dispatch on the subcommand, not on substrings: the unit globs contain
# '@autostart.service', which would fool a naive *start* pattern.
args=("$@")
if [[ "${args[0]}" == --user ]]; then args=("${args[@]:1}"); fi
case "${args[0]}" in
  is-enabled)
    cat "${SHIM_STATE_DIR}/is-enabled" 2>/dev/null || echo disabled
    ;;
  start)
    if [[ -f "${SHIM_STATE_DIR}/start-fails" ]]; then exit 1; fi
    touch "${SHIM_STATE_DIR}/monitor-alive"
    ;;
  stop)
    if [[ -f "${SHIM_STATE_DIR}/stop-creates-lockfile" ]]; then
      mkdir -p "${XDG_CACHE_HOME}/deja-dup/abc123"
      touch "${XDG_CACHE_HOME}/deja-dup/abc123/lockfile"
    fi
    ;;
esac
exit 0
EOF
  make_shim pgrep <<'EOF'
#!/bin/bash
pat="${*: -1}"
case "${pat}" in
  *duplicity*)
    if [[ -f "${SHIM_STATE_DIR}/duplicity-alive" ]]; then
      n=$(cat "${SHIM_STATE_DIR}/pgrep-count" 2>/dev/null || echo 0)
      n=$((n + 1))
      printf '%s' "${n}" > "${SHIM_STATE_DIR}/pgrep-count"
      limit=$(cat "${SHIM_STATE_DIR}/pgrep-limit" 2>/dev/null || echo 0)
      if (( limit > 0 && n > limit )); then
        rm -f "${SHIM_STATE_DIR}/duplicity-alive"
        exit 1
      fi
      if [[ "$*" == *-a* ]]; then echo '1234 duplicity'; fi
      exit 0
    fi
    exit 1
    ;;
  *deja-dup-monitor*)
    if [[ -f "${SHIM_STATE_DIR}/monitor-alive" ]]; then
      if [[ "$*" == *-a* ]]; then echo '1235 deja-dup-monitor'; fi
      exit 0
    fi
    exit 1
    ;;
  *)
    exit 1
    ;;
esac
EOF
  make_shim pkill <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "${SHIM_STATE_DIR}/pkill-calls"
rm -f "${SHIM_STATE_DIR}/duplicity-alive"
exit 0
EOF
  make_shim sleep <<'EOF'
#!/bin/bash
exit 0
EOF
  make_shim gtk-launch <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "${SHIM_STATE_DIR}/gtk-launch-calls"
touch "${SHIM_STATE_DIR}/monitor-alive"
exit 0
EOF
}
