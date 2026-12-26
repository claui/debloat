# shellcheck source=libexec/constants.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/constants.bash"

function __log {
  printf '%s %s\n' "$(date +%H:%M:%S)" "$*"
}

# Whether NAME is a known module.
function __known_module {
  local m
  for m in "${__MODULES[@]}"; do
    [[ "${m}" == "$1" ]] && return 0
  done
  return 1
}

# Whether NAME appears in the comma-separated LIST.
function __in_list {
  [[ ",${2}," == *",${1},"* ]]
}

# Purge one cache directory and account its size in __FREED_MIB.
# Absent directories are a no-op. Deleting cache files while apps run is
# safe: they just become cache misses; open handles stay valid on Linux.
function __purge_dir {
  local d="$1" sz
  [[ -d "${d}" ]] || return 0
  sz="$(du -sm -- "${d}" | cut -f1)"
  printf 'purging %-16s %6s MiB\n' "${d##*/}" "${sz}"
  rm -rf -- "${d}"
  __FREED_MIB=$(( ${__FREED_MIB:-0} + sz ))
}

export -f __log __known_module __in_list __purge_dir
