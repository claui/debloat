# Thumbnail cache (regenerated on demand).

# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/helpers.bash"

function __mod_thumbnails_available {
  [[ -d "${__CACHE_DIR}/thumbnails" ]]
}

function __mod_thumbnails_run {
  __purge_dir "${__CACHE_DIR}/thumbnails"
}

export -f __mod_thumbnails_available __mod_thumbnails_run
