#!/usr/bin/env bats
# shellcheck shell=bash
# End-to-end tests through the real bin/debloat stub. Each test cd's into
# the sandbox first, proving the tool is independent of the working
# directory it is invoked from.

load test_helper

setup() {
  common_setup
  install_service_shims
  cd "${TEST_TMP}" || return 1
}

@test "no-argument sweep of an empty sandbox skips everything and succeeds" {
  run "${PROJECT_ROOT}/bin/debloat"
  assert_success
  assert_output --partial '── firefox ──'
  assert_output --partial '── deja-dup ──'
  assert_output --partial '── summary ──'
  assert_output --partial 'freed ~0 MiB total'
  assert_output --partial 'root volume now:'
  refute_output --partial 'purging'
}

@test "sweep purges present caches and keeps unrelated ones" {
  seed_cache mozilla
  seed_cache thumbnails
  seed_cache pip
  mkdir -p "${XDG_CACHE_HOME}/mesa_shader_cache"
  touch "${XDG_CACHE_HOME}/mesa_shader_cache/keep"
  run "${PROJECT_ROOT}/bin/debloat"
  assert_success
  assert [ ! -d "${XDG_CACHE_HOME}/mozilla" ]
  assert [ ! -d "${XDG_CACHE_HOME}/thumbnails" ]
  assert [ ! -d "${XDG_CACHE_HOME}/pip" ]
  assert [ -f "${XDG_CACHE_HOME}/mesa_shader_cache/keep" ]
  assert_output --partial 'firefox        ok'
  assert_output --partial 'epiphany       skipped'
  refute_output --partial 'freed ~0 MiB'
}

@test "--only restricts the sweep" {
  seed_cache mozilla
  seed_cache epiphany
  run "${PROJECT_ROOT}/bin/debloat" --only=firefox
  assert_success
  assert [ ! -d "${XDG_CACHE_HOME}/mozilla" ]
  assert [ -d "${XDG_CACHE_HOME}/epiphany" ]
  refute_output --partial '── epiphany ──'
}

@test "--without excludes modules from the sweep" {
  seed_cache mozilla
  seed_cache thumbnails
  run "${PROJECT_ROOT}/bin/debloat" --without=firefox
  assert_success
  assert [ -d "${XDG_CACHE_HOME}/mozilla" ]
  assert [ ! -d "${XDG_CACHE_HOME}/thumbnails" ]
}

@test "config-disabled module stays out unless --with names it" {
  write_config <<'EOF'
{ "modules": { "pip": { "enabled": false } } }
EOF
  seed_cache pip
  run "${PROJECT_ROOT}/bin/debloat"
  assert_success
  assert [ -d "${XDG_CACHE_HOME}/pip" ]
  run "${PROJECT_ROOT}/bin/debloat" --with=pip
  assert_success
  assert [ ! -d "${XDG_CACHE_HOME}/pip" ]
}

@test "invalid config aborts the whole run" {
  write_config <<'EOF'
{ broken
EOF
  seed_cache mozilla
  run "${PROJECT_ROOT}/bin/debloat"
  assert_failure
  assert_output --partial 'is not a valid JSON object'
  assert [ -d "${XDG_CACHE_HOME}/mozilla" ]
}

@test "a failing module does not stop the others, and the exit code is 1" {
  seed_cache mozilla
  seed_cache deja-dup
  touch "${SHIM_STATE_DIR}/duplicity-alive"
  make_shim pkill <<'EOF'
#!/bin/bash
exit 0
EOF
  run "${PROJECT_ROOT}/bin/debloat"
  assert_failure
  assert [ ! -d "${XDG_CACHE_HOME}/mozilla" ]
  assert [ -d "${XDG_CACHE_HOME}/deja-dup" ]
  assert_output --partial 'firefox        ok'
  assert_output --partial 'deja-dup       failed'
}

@test "empty selection is a successful no-op" {
  run "${PROJECT_ROOT}/bin/debloat" \
    --without=firefox,epiphany,gnome-maps,gnome-software,thumbnails,pip,tracker,deja-dup
  assert_success
  assert_output --partial 'No modules selected'
}

@test "--list shows config state and target presence" {
  write_config <<'EOF'
{ "modules": { "pip": { "enabled": false } } }
EOF
  seed_cache mozilla
  run "${PROJECT_ROOT}/bin/debloat" --list
  assert_success
  assert_output --partial 'MODULE'
  assert_output --partial 'firefox        enabled   present'
  assert_output --partial 'pip            disabled  absent'
  assert_output --partial 'epiphany       enabled   absent'
}

@test "--help and --version work through the stub" {
  run "${PROJECT_ROOT}/bin/debloat" --help
  assert_success
  assert_output --partial 'Usage: debloat'
  run "${PROJECT_ROOT}/bin/debloat" --version
  assert_success
  assert_output --partial 'debloat v0.1.0'
}

@test "unknown options and modules fail through the stub" {
  run "${PROJECT_ROOT}/bin/debloat" --bogus
  assert_failure
  assert_output --partial 'Unknown option'
  run "${PROJECT_ROOT}/bin/debloat" --only=nosuchmodule
  assert_failure
  assert_output --partial "unknown module 'nosuchmodule'"
}
