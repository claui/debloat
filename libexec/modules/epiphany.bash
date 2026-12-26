# GNOME Web (epiphany) cache.

# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/helpers.bash"

function __mod_epiphany_available {
  [[ -d "${__CACHE_DIR}/epiphany" ]]
}

function __mod_epiphany_run {
  __purge_dir "${__CACHE_DIR}/epiphany"
}

export -f __mod_epiphany_available __mod_epiphany_run
