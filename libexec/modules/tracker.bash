# Tracker indexer caches. Only purged when the tracker miners are masked
# (disabled); otherwise skipped so we don't fight a running indexer. Kept
# from the ad-hoc cache-tidy tool.

# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/helpers.bash"

function __mod_tracker_available {
  [[ -d "${__CACHE_DIR}/tracker3" || -d "${__CACHE_DIR}/tracker" ]]
}

function __mod_tracker_run {
  if [[ "$(systemctl --user is-enabled tracker-miner-fs-3.service 2> /dev/null)" != masked ]]; then
    echo 'skipping tracker3/tracker: miners not masked (run the disable step first)'
    return 3
  fi
  __purge_dir "${__CACHE_DIR}/tracker3"
  __purge_dir "${__CACHE_DIR}/tracker"
}

export -f __mod_tracker_available __mod_tracker_run
