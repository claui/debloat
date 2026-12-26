# Firefox ESR HTTP disk cache (cache2 etc). Sessions/cookies/logins live in
# ~/.mozilla — NOT here — so nothing gets logged out.

# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/helpers.bash"

function __mod_firefox_available {
  [[ -d "${__CACHE_DIR}/mozilla" ]]
}

function __mod_firefox_run {
  __purge_dir "${__CACHE_DIR}/mozilla"
}

export -f __mod_firefox_available __mod_firefox_run
