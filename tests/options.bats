#!/usr/bin/env bats
# shellcheck shell=bash

load test_helper

@test "--version prints name and version" {
  load_framework
  run parse_options --version
  assert_success
  assert_output --partial 'debloat v0.1.0'
}

@test "-V is the short form of --version" {
  load_framework
  run parse_options -V
  assert_success
  assert_output --partial 'debloat v'
}

@test "--help prints usage" {
  load_framework
  run parse_options --help
  assert_success
  assert_output --partial 'Usage: debloat'
  assert_output --partial '--only=MODULE'
}

@test "-h is the short form of --help" {
  load_framework
  run parse_options -h
  assert_success
  assert_output --partial 'Usage:'
}

@test "unknown option is rejected" {
  load_framework
  run parse_options --bogus
  assert_failure
  assert_output --partial 'Unknown option --bogus'
}

@test "positional arguments are rejected" {
  load_framework
  run parse_options firefox
  assert_failure
  assert_output --partial "Unexpected argument 'firefox'"
}

@test "--only accepts a single module" {
  load_framework
  parse_options --only=firefox
  assert_equal "${__ONLY}" firefox
}

@test "--only accepts a comma-separated list" {
  load_framework
  parse_options --only=deja-dup,firefox,pip
  assert_equal "${__ONLY}" deja-dup,firefox,pip
}

@test "--without and --with are parsed" {
  load_framework
  parse_options --without=tracker --with=deja-dup
  assert_equal "${__WITHOUT}" tracker
  assert_equal "${__WITH}" deja-dup
}

@test "--list sets the list flag" {
  load_framework
  parse_options --list
  assert_equal "${__LIST}" 1
}

@test "bare --only without a value is rejected" {
  load_framework
  run parse_options --only
  assert_failure
  assert_output --partial 'requires a value'
}

@test "bare --without and --with without a value are rejected" {
  load_framework
  run parse_options --without
  assert_failure
  run parse_options --with
  assert_failure
}

@test "unknown module in --only is rejected" {
  load_framework
  run parse_options --only=firefox,nosuchmodule
  assert_failure
  assert_output --partial "unknown module 'nosuchmodule'"
}

@test "unknown module in --without is rejected" {
  load_framework
  run parse_options --without=nosuchmodule
  assert_failure
  assert_output --partial "unknown module 'nosuchmodule'"
}

@test "unknown module in --with is rejected" {
  load_framework
  run parse_options --with=nosuchmodule
  assert_failure
  assert_output --partial "unknown module 'nosuchmodule'"
}

@test "malformed module lists are rejected" {
  load_framework
  run parse_options --only=firefox,
  assert_failure
  assert_output --partial 'invalid module list'
  run parse_options --only=,firefox
  assert_failure
  run parse_options --only=firefox,,pip
  assert_failure
  run parse_options --only='firefox pip'
  assert_failure
  run parse_options --only=FIREFOX
  assert_failure
}

@test "--with cannot be combined with --only" {
  load_framework
  run parse_options --only=firefox --with=tracker
  assert_failure
  assert_output --partial '--with cannot be combined with --only'
}

@test "--only and --without can be combined" {
  load_framework
  parse_options --only=firefox,pip --without=pip
  assert_equal "${__ONLY}" firefox,pip
  assert_equal "${__WITHOUT}" pip
}
