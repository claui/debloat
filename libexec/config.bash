# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/helpers.bash"

# Normalized config JSON; '{}' when no config file exists.
if [[ -z "${__CONFIG_JSON:-}" ]]; then
  __CONFIG_JSON='{}'
fi

function __load_config {
  __CONFIG_JSON='{}'
  [[ -e "${__CONFIG_FILE}" ]] || return 0
  local err
  # Slurp so that empty files and files with several JSON values are
  # rejected too (plain `jq -e` exits 0 when it produces no output at all).
  if ! err="$(jq -e -s 'length == 1 and (.[0] | type == "object")' -- "${__CONFIG_FILE}" 2>&1 >/dev/null)"; then
    echo >&2 "Error: ${__CONFIG_FILE} is not a valid JSON object${err:+: ${err}}"
    return 1
  fi
  __CONFIG_JSON="$(< "${__CONFIG_FILE}")"
  __validate_config
}

function __validate_config {
  local key name opt t
  while read -r key; do
    if [[ "${key}" != modules ]]; then
      echo >&2 "Error: unknown config key '${key}'"
      return 1
    fi
  done < <(jq -r 'keys_unsorted[]' <<< "${__CONFIG_JSON}")
  t="$(jq -r '.modules | type' <<< "${__CONFIG_JSON}")"
  if [[ "${t}" != object && "${t}" != null ]]; then
    echo >&2 'Error: "modules" must be an object'
    return 1
  fi
  while read -r name; do
    if ! __known_module "${name}"; then
      echo >&2 "Error: unknown module '${name}' in ${__CONFIG_FILE}"
      return 1
    fi
    t="$(jq -r --arg m "${name}" '.modules[$m] | type' <<< "${__CONFIG_JSON}")"
    if [[ "${t}" != object ]]; then
      echo >&2 "Error: config for module '${name}' must be an object"
      return 1
    fi
    while read -r opt; do
      case "${opt}" in
        enabled) ;;
        wait|restart)
          if [[ "${name}" != deja-dup ]]; then
            echo >&2 "Error: option '${opt}' is only valid for module 'deja-dup'"
            return 1
          fi
          ;;
        *)
          echo >&2 "Error: unknown option '${opt}' for module '${name}'"
          return 1
          ;;
      esac
      t="$(jq -r --arg m "${name}" --arg o "${opt}" '.modules[$m][$o] | type' <<< "${__CONFIG_JSON}")"
      if [[ "${t}" != boolean ]]; then
        echo >&2 "Error: option '${opt}' of module '${name}' must be a boolean"
        return 1
      fi
    done < <(jq -r --arg m "${name}" '.modules[$m] | keys_unsorted[]' <<< "${__CONFIG_JSON}")
  done < <(jq -r '(.modules // {}) | keys_unsorted[]' <<< "${__CONFIG_JSON}")
}

# Read a boolean module option, falling back to DEFAULT (true/false).
# Note: jq's `//` operator cannot be used here — it treats a stored `false`
# as absent and would return the default.
function __config_bool {
  local m="$1" key="$2" default="$3"
  jq -r --arg m "${m}" --arg k "${key}" --argjson d "${default}" \
    '.modules[$m][$k] | if . == null then $d else . end' <<< "${__CONFIG_JSON}"
}

function __module_enabled {
  [[ "$(__config_bool "$1" enabled true)" == true ]]
}

export -f __load_config __validate_config __config_bool __module_enabled
