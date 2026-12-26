# pip download cache.

# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/helpers.bash"

function __mod_pip_available {
  [[ -d "${__CACHE_DIR}/pip" ]]
}

function __mod_pip_run {
  __purge_dir "${__CACHE_DIR}/pip"
}

export -f __mod_pip_available __mod_pip_run
