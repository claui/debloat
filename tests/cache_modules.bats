#!/usr/bin/env bats
# shellcheck shell=bash

load test_helper

# --- per-module gating and purging -------------------------------------

@test "firefox module is gated on the mozilla cache dir" {
  load_framework
  run __mod_firefox_available
  assert_failure
  seed_cache mozilla
  __mod_firefox_available
}

@test "firefox module purges mozilla and reports the freed space" {
  load_framework
  seed_cache mozilla
  run __mod_firefox_run
  assert_success
  assert_output --partial 'purging mozilla'
  assert [ ! -d "${XDG_CACHE_HOME}/mozilla" ]
}

@test "epiphany module is gated and purges" {
  load_framework
  run __mod_epiphany_available
  assert_failure
  seed_cache epiphany
  __mod_epiphany_available
  __mod_epiphany_run
  assert [ ! -d "${XDG_CACHE_HOME}/epiphany" ]
}

@test "gnome-software module is gated and purges" {
  load_framework
  run __mod_gnome_software_available
  assert_failure
  seed_cache gnome-software
  __mod_gnome_software_available
  __mod_gnome_software_run
  assert [ ! -d "${XDG_CACHE_HOME}/gnome-software" ]
}

@test "thumbnails module is gated and purges" {
  load_framework
  run __mod_thumbnails_available
  assert_failure
  seed_cache thumbnails
  __mod_thumbnails_available
  __mod_thumbnails_run
  assert [ ! -d "${XDG_CACHE_HOME}/thumbnails" ]
}

@test "pip module is gated and purges" {
  load_framework
  run __mod_pip_available
  assert_failure
  seed_cache pip
  __mod_pip_available
  __mod_pip_run
  assert [ ! -d "${XDG_CACHE_HOME}/pip" ]
}

@test "gnome-maps gate accepts any of its three cache dirs" {
  load_framework
  run __mod_gnome_maps_available
  assert_failure
  seed_cache champlain
  __mod_gnome_maps_available
}

@test "gnome-maps purges all present dirs and tolerates absent ones" {
  load_framework
  seed_cache geocode-glib
  seed_cache shumate
  run __mod_gnome_maps_run
  assert_success
  assert_output --partial 'purging geocode-glib'
  assert_output --partial 'purging shumate'
  refute_output --partial 'champlain'
  assert [ ! -d "${XDG_CACHE_HOME}/geocode-glib" ]
  assert [ ! -d "${XDG_CACHE_HOME}/shumate" ]
}

# --- tracker safety check ----------------------------------------------

@test "tracker module is gated on tracker3 or tracker cache dirs" {
  load_framework
  run __mod_tracker_available
  assert_failure
  seed_cache tracker
  __mod_tracker_available
}

@test "tracker purges both caches when the miners are masked" {
  load_framework
  install_service_shims
  echo masked > "${SHIM_STATE_DIR}/is-enabled"
  seed_cache tracker3
  seed_cache tracker
  run __mod_tracker_run
  assert_success
  assert_output --partial 'purging tracker3'
  assert_output --partial 'purging tracker'
  assert [ ! -d "${XDG_CACHE_HOME}/tracker3" ]
  assert [ ! -d "${XDG_CACHE_HOME}/tracker" ]
}

@test "tracker skips with exit 3 when the miners are not masked" {
  load_framework
  install_service_shims
  echo enabled > "${SHIM_STATE_DIR}/is-enabled"
  seed_cache tracker3
  run __mod_tracker_run
  assert_equal "${status}" 3
  assert_output --partial 'miners not masked'
  assert [ -d "${XDG_CACHE_HOME}/tracker3" ]
}

@test "tracker skips when systemctl is unavailable or fails" {
  load_framework
  make_shim systemctl <<'EOF'
#!/bin/bash
exit 1
EOF
  seed_cache tracker3
  run __mod_tracker_run
  assert_equal "${status}" 3
  assert [ -d "${XDG_CACHE_HOME}/tracker3" ]
}

# --- shared purge helper ------------------------------------------------

@test "__purge_dir is a no-op for absent directories" {
  load_framework
  __FREED_MIB=0
  run __purge_dir "${XDG_CACHE_HOME}/does-not-exist"
  assert_success
  assert_output ''
}

@test "freed space accumulates across purged directories" {
  load_framework
  seed_cache mozilla
  seed_cache thumbnails
  local expected=$(( $(du -sm "${XDG_CACHE_HOME}/mozilla" | cut -f1) \
    + $(du -sm "${XDG_CACHE_HOME}/thumbnails" | cut -f1) ))
  __FREED_MIB=0
  __mod_firefox_run
  __mod_thumbnails_run
  assert_equal "${__FREED_MIB}" "${expected}"
}

@test "unrelated cache dirs are never touched by the cache modules" {
  load_framework
  local d
  for d in mesa_shader_cache opencode geary flatpak feuerhuhn-storage; do
    mkdir -p -- "${XDG_CACHE_HOME}/${d}"
    touch "${XDG_CACHE_HOME}/${d}/keep"
  done
  touch "${XDG_CACHE_HOME}/icon-cache.kcache"
  seed_cache mozilla
  seed_cache pip
  __mod_firefox_run
  __mod_pip_run
  for d in mesa_shader_cache opencode geary flatpak feuerhuhn-storage; do
    assert [ -f "${XDG_CACHE_HOME}/${d}/keep" ]
  done
  assert [ -f "${XDG_CACHE_HOME}/icon-cache.kcache" ]
}
