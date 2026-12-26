# GNOME Software appstream metadata and screenshots (re-downloaded on next
# use).

# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/helpers.bash"

function __mod_gnome_software_available {
  [[ -d "${__CACHE_DIR}/gnome-software" ]]
}

function __mod_gnome_software_run {
  __purge_dir "${__CACHE_DIR}/gnome-software"
}

export -f __mod_gnome_software_available __mod_gnome_software_run
