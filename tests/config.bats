#!/usr/bin/env bats
# shellcheck shell=bash

load test_helper

@test "absent config file means empty config and all modules enabled" {
  load_framework
  __load_config
  assert_equal "${__CONFIG_JSON}" '{}'
  __module_enabled firefox
  __module_enabled deja-dup
}

@test "modules can be disabled in the config" {
  load_framework
  write_config <<'EOF'
{ "modules": { "tracker": { "enabled": false } } }
EOF
  __load_config
  run __module_enabled tracker
  assert_failure
  __module_enabled firefox
}

@test "enabled=true is the explicit default" {
  load_framework
  write_config <<'EOF'
{ "modules": { "pip": { "enabled": true } } }
EOF
  __load_config
  __module_enabled pip
}

@test "invalid JSON is rejected" {
  load_framework
  write_config <<'EOF'
{ not json
EOF
  run __load_config
  assert_failure
  assert_output --partial 'is not a valid JSON object'
}

@test "empty config file is rejected" {
  load_framework
  : > "${DEBLOAT_CONFIG}"
  run __load_config
  assert_failure
  assert_output --partial 'is not a valid JSON object'
}

@test "non-object top level is rejected" {
  load_framework
  write_config <<'EOF'
[1, 2, 3]
EOF
  run __load_config
  assert_failure
  assert_output --partial 'is not a valid JSON object'
}

@test "unknown top-level key is rejected" {
  load_framework
  write_config <<'EOF'
{ "moduels": {} }
EOF
  run __load_config
  assert_failure
  assert_output --partial "unknown config key 'moduels'"
}

@test "non-object modules value is rejected" {
  load_framework
  write_config <<'EOF'
{ "modules": [] }
EOF
  run __load_config
  assert_failure
  assert_output --partial '"modules" must be an object'
}

@test "unknown module in config is rejected" {
  load_framework
  write_config <<'EOF'
{ "modules": { "firefx": { "enabled": false } } }
EOF
  run __load_config
  assert_failure
  assert_output --partial "unknown module 'firefx'"
}

@test "non-object module config is rejected" {
  load_framework
  write_config <<'EOF'
{ "modules": { "firefox": false } }
EOF
  run __load_config
  assert_failure
  assert_output --partial "config for module 'firefox' must be an object"
}

@test "unknown module option is rejected" {
  load_framework
  write_config <<'EOF'
{ "modules": { "firefox": { "enbled": false } } }
EOF
  run __load_config
  assert_failure
  assert_output --partial "unknown option 'enbled' for module 'firefox'"
}

@test "non-boolean enabled is rejected" {
  load_framework
  write_config <<'EOF'
{ "modules": { "firefox": { "enabled": "no" } } }
EOF
  run __load_config
  assert_failure
  assert_output --partial "option 'enabled' of module 'firefox' must be a boolean"
}

@test "wait and restart are only valid for deja-dup" {
  load_framework
  write_config <<'EOF'
{ "modules": { "firefox": { "wait": true } } }
EOF
  run __load_config
  assert_failure
  assert_output --partial "option 'wait' is only valid for module 'deja-dup'"
}

@test "deja-dup wait and restart options are read with defaults" {
  load_framework
  __load_config
  assert_equal "$(__config_bool deja-dup wait false)" false
  assert_equal "$(__config_bool deja-dup restart true)" true
  write_config <<'EOF'
{ "modules": { "deja-dup": { "wait": true, "restart": false } } }
EOF
  __load_config
  assert_equal "$(__config_bool deja-dup wait false)" true
  assert_equal "$(__config_bool deja-dup restart true)" false
}

@test "non-boolean deja-dup option is rejected" {
  load_framework
  write_config <<'EOF'
{ "modules": { "deja-dup": { "restart": 1 } } }
EOF
  run __load_config
  assert_failure
  assert_output --partial "option 'restart' of module 'deja-dup' must be a boolean"
}

@test "DEBLOAT_CONFIG overrides the config location" {
  export DEBLOAT_CONFIG="${TEST_TMP}/elsewhere.json"
  load_framework
  write_config <<'EOF'
{ "modules": { "pip": { "enabled": false } } }
EOF
  __load_config
  run __module_enabled pip
  assert_failure
}

@test "loading modules after the config does not clobber it" {
  load_framework
  write_config <<'EOF'
{ "modules": { "pip": { "enabled": false } } }
EOF
  __load_config
  __load_modules
  run __module_enabled pip
  assert_failure
}
