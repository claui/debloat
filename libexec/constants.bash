# Paths used by debloat. Each can be overridden via the environment,
# which is mainly useful for testing against a synthetic tree.

export __CACHE_DIR="${XDG_CACHE_HOME:-${HOME}/.cache}"
export __CONFIG_FILE="${DEBLOAT_CONFIG:-${XDG_CONFIG_HOME:-${HOME}/.config}/debloat.json}"

# Where stale duplicity staging dirs (duplicity-*-tempdir) are looked for.
export __STAGING_DIR="${DEBLOAT_TMP_DIR:-/tmp}"

# Hard-coded module run order: cheap, safe cache purges first; the
# service-stopping deja-dup cleanup last. Selection flags (--only,
# --without, --with) filter this list but never reorder it.
__MODULES=(firefox epiphany gnome-maps gnome-software thumbnails pip tracker deja-dup)

declare -A __MODULE_DESC=(
  [firefox]='Firefox ESR HTTP disk cache (mozilla)'
  [epiphany]='GNOME Web (epiphany) cache'
  [gnome-maps]='GNOME Maps caches (geocode-glib, champlain, shumate)'
  [gnome-software]='GNOME Software appstream metadata and screenshots'
  [thumbnails]='Thumbnail cache (regenerated on demand)'
  [pip]='pip download cache'
  [tracker]='Tracker indexer caches (only when the miners are masked)'
  [deja-dup]='DejaDup local duplicity cache and stale staging dirs'
)
