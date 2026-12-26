<!-- markdownlint-configure-file { "MD025": { "level": 2 } } -->

# Synopsis

```shell
debloat [FLAGS]
```

# Description

`debloat` is an opinionated, topgrade-style sweep of regenerable junk for
Debian Bookworm phones (including PureOS Crimson). With no arguments, it
runs all enabled modules in a hard-coded order, prints a section per
module, and finishes with a summary of what ran, what was skipped, and how
much space was freed.

# Modules

In hard-coded run order:

`firefox`
: Firefox ESR HTTP disk cache (`~/.cache/mozilla`, cache2 etc).

`epiphany`
: GNOME Web cache (`~/.cache/epiphany`).

`gnome-maps`
: GNOME Maps caches: `geocode-glib`, `champlain` and `shumate`.

`gnome-software`
: GNOME Software appstream metadata and screenshots.

`thumbnails`
: Thumbnail cache.

`pip`
: pip download cache.

`tracker`
: Tracker indexer caches (`tracker3`, `tracker`), but only if the tracker
  miners are masked (disabled). Otherwise the module skips itself so it
  does not fight a running indexer.

`deja-dup`
: DejaDup local duplicity cache (`~/.cache/deja-dup`) plus stale
  `duplicity-*-tempdir` staging dirs in `/tmp`. Stops the DejaDup units
  first (killing an in-progress backup by default.)
  Purges the cache and restarts the monitor afterwards.

# Flags

`--only=MODULE[,MODULE,...]`
: Run only the named modules, regardless of config enablement. The
  hard-coded run order is preserved. Cannot be combined with `--with`.

`--without=MODULE[,MODULE,...]`
: Skip the named modules. Always wins, including over `--with`.

`--with=MODULE[,MODULE,...]`
: Also run modules that are disabled in the config. Cannot be combined
  with `--only` (which already selects explicitly).

`--list`
: List all modules with their config state (enabled/disabled), whether
  their target is present, and a short description.

`-V`, `--version`
: Show version.

`-h`, `--help`
: Show usage.


# Configuration

The config file lives at `~/.config/debloat.json` (honoring
`XDG_CONFIG_HOME`).
It is optional; without it, every module is enabled.

Example:

```json
{
  "modules": {
    "tracker": { "enabled": false },
    "deja-dup": { "wait": true, "restart": false }
  }
}
```

Per-module options:

`enabled`
: Boolean, default `true`. When `false`, the module does not run by
  default; include it ad hoc with `--with=MODULE` (or `--only=MODULE`).

`wait` (deja-dup only)
: Boolean, default `false`. When `true`, let a running backup finish
  before stopping DejaDup politely, instead of killing it. If a lockfile
  remains after the stop (backup caught mid-run), the cache is left alone
  and the module fails.

`restart` (deja-dup only)
: Boolean, default `true`. When `false`, leave the monitor stopped after
  cleaning; restart it later with
  `gtk-launch org.gnome.DejaDup.Monitor`.

# Environment

`XDG_CACHE_HOME`
: Override the cache root (default `~/.cache`).

`XDG_CONFIG_HOME`
: Override the config directory (default `~/.config`).

`DEBLOAT_CONFIG`
: Override the config file path entirely (mainly for testing).

`DEBLOAT_TMP_DIR`
: Override where stale `duplicity-*-tempdir` staging dirs are looked for
  (default `/tmp`; mainly for testing).

# Exit status

`0`
: The sweep completed. Skipped modules (absent target, or a safety skip
  such as unmasked tracker miners) are not failures.

`1`
: At least one module failed, or the config/command line was rejected.

# Examples

Run everything that is enabled and present:

```shell
debloat
```

Only clean the browser caches:

```shell
debloat --only=firefox,epiphany
```

Run the usual sweep, but leave DejaDup alone today:

```shell
debloat --without=deja-dup
```

Run the tracker cleanup even though it is disabled in the config:

```shell
debloat --with=tracker
```
