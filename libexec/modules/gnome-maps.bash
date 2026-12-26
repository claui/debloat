# GNOME Maps caches: geocode-glib (place-name -> coordinates lookups, also
# used by GNOME Weather), champlain and shumate (map tiles). All of them are
# re-downloaded or recomputed on next use.

# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/helpers.bash"

function __mod_gnome_maps_available {
  [[ -d "${__CACHE_DIR}/geocode-glib" || -d "${__CACHE_DIR}/champlain" || -d "${__CACHE_DIR}/shumate" ]]
}

function __mod_gnome_maps_run {
  local d
  for d in geocode-glib champlain shumate; do
    __purge_dir "${__CACHE_DIR}/${d}"
  done
}

export -f __mod_gnome_maps_available __mod_gnome_maps_run
