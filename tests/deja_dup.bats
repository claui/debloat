#!/usr/bin/env bats
# shellcheck shell=bash

load test_helper

setup() {
  common_setup
  install_service_shims
  load_framework
}

# --- gating -------------------------------------------------------------

@test "deja-dup is gated on cache or own staging dirs" {
  run __mod_deja_dup_available
  assert_failure
  seed_cache deja-dup
  __mod_deja_dup_available
}

@test "deja-dup gate passes with only an own staging dir" {
  seed_staging duplicity-abc-tempdir
  __mod_deja_dup_available
}

@test "deja-dup gate ignores foreign staging dirs" {
  seed_staging duplicity-foreign-tempdir
  # Simulate foreign ownership without root.
  # shellcheck disable=SC2317  # invoked indirectly by the framework
  __deja_dup_staging_owned() { return 1; }
  run __mod_deja_dup_available
  assert_failure
}

# --- backup detection ---------------------------------------------------

@test "backup_active detects a running duplicity" {
  touch "${SHIM_STATE_DIR}/duplicity-alive"
  __deja_dup_backup_active
}

@test "backup_active detects a lockfile without a process" {
  seed_cache deja-dup/abc123
  touch "${XDG_CACHE_HOME}/deja-dup/abc123/lockfile"
  __deja_dup_backup_active
}

@test "backup_active is false for an idle cache" {
  seed_cache deja-dup
  run __deja_dup_backup_active
  assert_failure
}

# --- default (kill) path --------------------------------------------------

@test "default run kills units, cleans cache and staging, restarts monitor" {
  seed_cache deja-dup
  seed_staging duplicity-abc-tempdir
  run __mod_deja_dup_run
  assert_success
  assert_output --partial 'killing DejaDup units (SIGKILL)'
  assert_output --partial 'deleting cache'
  assert_output --partial 'removing stale staging dir'
  assert_output --partial 'monitor is running again'
  assert [ ! -d "${XDG_CACHE_HOME}/deja-dup" ]
  assert [ ! -d "${DEBLOAT_TMP_DIR}/duplicity-abc-tempdir" ]
  run grep -F 'kill --signal=SIGKILL' "${SHIM_STATE_DIR}/systemctl-calls"
  assert_success
  run grep -F 'start app-org.gnome.DejaDup.Monitor@autostart.service' "${SHIM_STATE_DIR}/systemctl-calls"
  assert_success
}

@test "default run kills an in-progress backup and purges its lockfile" {
  seed_cache deja-dup/abc123
  touch "${XDG_CACHE_HOME}/deja-dup/abc123/lockfile"
  touch "${SHIM_STATE_DIR}/duplicity-alive"
  run __mod_deja_dup_run
  assert_success
  assert_output --partial 'backup in progress — killing it'
  assert_output --partial 'killing leftover processes outside the units'
  assert [ -f "${SHIM_STATE_DIR}/pkill-calls" ]
  assert [ ! -d "${XDG_CACHE_HOME}/deja-dup" ]
}

@test "run fails and keeps the cache when processes survive the kill" {
  seed_cache deja-dup
  touch "${SHIM_STATE_DIR}/duplicity-alive"
  # pkill that does not actually kill anything.
  make_shim pkill <<'EOF'
#!/bin/bash
exit 0
EOF
  run __mod_deja_dup_run
  assert_failure
  assert_output --partial 'processes still alive; cache NOT deleted'
  assert [ -d "${XDG_CACHE_HOME}/deja-dup" ]
}

# --- polite (wait) path ---------------------------------------------------

@test "wait=true lets a running backup finish, then stops politely" {
  write_config <<'EOF'
{ "modules": { "deja-dup": { "wait": true } } }
EOF
  __load_config
  seed_cache deja-dup
  touch "${SHIM_STATE_DIR}/duplicity-alive"
  echo 2 > "${SHIM_STATE_DIR}/pgrep-limit"
  run __mod_deja_dup_run
  assert_success
  assert_output --partial 'waiting for it to finish'
  assert_output --partial 'backup finished'
  assert_output --partial 'stopping DejaDup units'
  assert [ ! -d "${XDG_CACHE_HOME}/deja-dup" ]
  run grep -F 'kill --signal=SIGKILL' "${SHIM_STATE_DIR}/systemctl-calls"
  assert_failure
}

@test "wait=true without a running backup stops without waiting" {
  write_config <<'EOF'
{ "modules": { "deja-dup": { "wait": true } } }
EOF
  __load_config
  seed_cache deja-dup
  run __mod_deja_dup_run
  assert_success
  refute_output --partial 'waiting for it to finish'
  assert_output --partial 'stopping DejaDup units'
  assert [ ! -d "${XDG_CACHE_HOME}/deja-dup" ]
}

@test "wait=true aborts without deleting when a lockfile remains after stop" {
  write_config <<'EOF'
{ "modules": { "deja-dup": { "wait": true } } }
EOF
  __load_config
  seed_cache deja-dup
  touch "${SHIM_STATE_DIR}/stop-creates-lockfile"
  run __mod_deja_dup_run
  assert_failure
  assert_output --partial 'backup was interrupted mid-run'
  assert_output --partial 'cache NOT deleted'
  assert [ -d "${XDG_CACHE_HOME}/deja-dup" ]
  assert_output --partial 'monitor is running again'
}

# --- restart policy -------------------------------------------------------

@test "restart=false leaves the monitor stopped" {
  write_config <<'EOF'
{ "modules": { "deja-dup": { "restart": false } } }
EOF
  __load_config
  seed_cache deja-dup
  run __mod_deja_dup_run
  assert_success
  assert_output --partial 'monitor left stopped'
  assert_output --partial 'gtk-launch org.gnome.DejaDup.Monitor'
  run grep -F -e '--user start' "${SHIM_STATE_DIR}/systemctl-calls"
  assert_failure
}

@test "an already running monitor is not started again" {
  seed_cache deja-dup
  touch "${SHIM_STATE_DIR}/monitor-alive"
  run __mod_deja_dup_run
  assert_success
  assert_output --partial 'monitor already running'
  run grep -F -e '--user start' "${SHIM_STATE_DIR}/systemctl-calls"
  assert_failure
}

@test "monitor start falls back to gtk-launch when the service fails" {
  seed_cache deja-dup
  touch "${SHIM_STATE_DIR}/start-fails"
  run __mod_deja_dup_run
  assert_success
  assert_output --partial 'falling back to gtk-launch'
  assert [ -f "${SHIM_STATE_DIR}/gtk-launch-calls" ]
  run grep -F 'org.gnome.DejaDup.Monitor' "${SHIM_STATE_DIR}/gtk-launch-calls"
  assert_success
}

@test "run fails when the monitor does not come up at all" {
  seed_cache deja-dup
  touch "${SHIM_STATE_DIR}/start-fails"
  make_shim gtk-launch <<'EOF'
#!/bin/bash
exit 0
EOF
  run __mod_deja_dup_run
  assert_failure
  assert_output --partial 'monitor did not come up'
}

# --- staging dir ownership ------------------------------------------------

@test "foreign staging dirs are skipped, own ones removed" {
  seed_staging duplicity-own-tempdir
  seed_staging duplicity-foreign-tempdir
  # shellcheck disable=SC2317  # invoked indirectly by the framework
  __deja_dup_staging_owned() { [[ "$1" != *foreign* ]]; }
  run __mod_deja_dup_run
  assert_success
  assert_output --partial 'skipping foreign staging dir'
  assert [ ! -d "${DEBLOAT_TMP_DIR}/duplicity-own-tempdir" ]
  assert [ -d "${DEBLOAT_TMP_DIR}/duplicity-foreign-tempdir" ]
}

@test "staging dirs are cleaned even when the cache is already absent" {
  seed_staging duplicity-abc-tempdir
  run __mod_deja_dup_run
  assert_success
  assert_output --partial 'cache already absent'
  assert [ ! -d "${DEBLOAT_TMP_DIR}/duplicity-abc-tempdir" ]
}
