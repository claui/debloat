#!/usr/bin/env bats
# shellcheck shell=bash

load test_helper

@test "default selection is all modules in hard-coded order" {
  load_framework
  __load_config
  run __select_modules
  assert_success
  assert_output "$(printf '%s\n' \
    firefox epiphany gnome-maps gnome-software thumbnails pip tracker deja-dup)"
}

@test "config-disabled modules drop out of the default selection" {
  load_framework
  write_config <<'EOF'
{ "modules": { "tracker": { "enabled": false }, "pip": { "enabled": false } } }
EOF
  __load_config
  run __select_modules
  assert_output "$(printf '%s\n' \
    firefox epiphany gnome-maps gnome-software thumbnails deja-dup)"
}

@test "--with re-adds config-disabled modules" {
  load_framework
  write_config <<'EOF'
{ "modules": { "tracker": { "enabled": false } } }
EOF
  __load_config
  parse_options --with=tracker
  run __select_modules
  assert_output "$(printf '%s\n' \
    firefox epiphany gnome-maps gnome-software thumbnails pip tracker deja-dup)"
}

@test "--without removes modules" {
  load_framework
  __load_config
  parse_options --without=firefox,deja-dup
  run __select_modules
  assert_output "$(printf '%s\n' \
    epiphany gnome-maps gnome-software thumbnails pip tracker)"
}

@test "--only restricts the selection and keeps the hard-coded order" {
  load_framework
  __load_config
  parse_options --only=deja-dup,firefox,pip
  run __select_modules
  assert_output "$(printf '%s\n' firefox pip deja-dup)"
}

@test "--only overrides config disablement" {
  load_framework
  write_config <<'EOF'
{ "modules": { "firefox": { "enabled": false } } }
EOF
  __load_config
  parse_options --only=firefox
  run __select_modules
  assert_output 'firefox'
}

@test "--only combined with --without subtracts" {
  load_framework
  __load_config
  parse_options --only=firefox,pip,tracker --without=pip
  run __select_modules
  assert_output "$(printf '%s\n' firefox tracker)"
}

@test "--without wins over --with" {
  load_framework
  write_config <<'EOF'
{ "modules": { "tracker": { "enabled": false } } }
EOF
  __load_config
  parse_options --with=tracker --without=tracker
  run __select_modules
  assert_output "$(printf '%s\n' \
    firefox epiphany gnome-maps gnome-software thumbnails pip deja-dup)"
}

@test "--without can empty the selection" {
  load_framework
  __load_config
  parse_options --without=firefox,epiphany,gnome-maps,gnome-software,thumbnails,pip,tracker,deja-dup
  run __select_modules
  assert_success
  assert_output ''
}
