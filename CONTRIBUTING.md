# Contributing to Debloat my eMMC

## Setting up Debloat my eMMC for development

To set up Debloat my eMMC for development, you need
Bash, Shellcheck, jq, bats, bats-assert, and bats-support installed on
your system. On Debian bookworm / PureOS crimson:

```shell
sudo apt install shellcheck jq bats bats-assert bats-support
```

## Generating the man page

To generate the man page, run:

```shell
sphinx-build -aqEW -b man doc/sphinx build/man
```

Note: This requires the `myst-parser` and `sphinx` Python packages
to be installed.

To open the generated man page, run:

```shell
man build/man/debloat.1
```

## Running the linter

To execute the linter, run:

```shell
shellcheck bin/* libexec/*.bash libexec/modules/*.bash tests/test_helper.bash tests/*.bats
```

## Running the tests

The test suite uses bats with bats-assert/bats-support.
It runs in a sandbox and doesn't require a network.

To run the whole suite:

```shell
bats tests/
```

To run a single test file:

```shell
bats tests/deja_dup.bats
```

To run a single test by name (substring match via `-f`):

```shell
bats -f 'wait=true lets a running backup finish' tests/deja_dup.bats
```

The suite also runs automatically during `debuild`/`dpkg-buildpackage`,
unless the `nocheck` build profile (`-Pnocheck`) or
`DEB_BUILD_OPTIONS=nocheck` is given.
