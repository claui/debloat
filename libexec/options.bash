# shellcheck source=libexec/version.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/version.bash"
# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/helpers.bash"

__ONLY=''
__WITHOUT=''
__WITH=''
__LIST=0

function parse_options {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -V|--version)
        echo >&2 "${BASENAME} v${__VERSION}"
        exit 0
        ;;
      -h|--help)
        __usage
        exit 0
        ;;
      --only=*)
        __ONLY="${1#*=}"
        ;;
      --without=*)
        __WITHOUT="${1#*=}"
        ;;
      --with=*)
        __WITH="${1#*=}"
        ;;
      --list)
        __LIST=1
        ;;
      --only|--without|--with)
        echo >&2 "Error: ${1} requires a value: ${1}=MODULE[,MODULE,...]"
        return 1
        ;;
      -*)
        echo >&2 "Error: Unknown option ${1}"
        return 1
        ;;
      *)
        echo >&2 "Error: Unexpected argument '${1}' (module selection uses --only/--without/--with)"
        return 1
        ;;
    esac
    shift
  done
  __validate_selection
}

function __validate_selection {
  local list name
  local -a names
  for list in "${__ONLY}" "${__WITHOUT}" "${__WITH}"; do
    [[ -z "${list}" ]] && continue
    if [[ ! "${list}" =~ ^[a-z0-9-]+(,[a-z0-9-]+)*$ ]]; then
      echo >&2 "Error: invalid module list '${list}' (expected MODULE[,MODULE,...])"
      return 1
    fi
    IFS=, read -ra names <<< "${list}"
    for name in "${names[@]}"; do
      if ! __known_module "${name}"; then
        echo >&2 "Error: unknown module '${name}' (see --list)"
        return 1
      fi
    done
  done
  if [[ -n "${__ONLY}" && -n "${__WITH}" ]]; then
    echo >&2 'Error: --with cannot be combined with --only (--only already selects explicitly)'
    return 1
  fi
}

function __usage {
  cat << EOF
Usage: ${BASENAME} [FLAGS]

Runs all enabled debloating modules in a fixed order, topgrade-style.
A module runs only if its target bloat is actually present; otherwise it
is skipped. With no flags, every module enabled in the config runs.

Flags:
  --only=MODULE[,MODULE,...]     Run only these modules, regardless of config
                                 enablement. The run order stays fixed.
  --without=MODULE[,MODULE,...]  Skip these modules.
  --with=MODULE[,MODULE,...]     Also run modules disabled in the config.
                                 Cannot be combined with --only.
  --list                         List modules, their config state, and
                                 whether their target is present.
  -V, --version                  Show version.
  -h, --help                     Show this help.

Modules (in run order): ${__MODULES[*]}

Config: ${__CONFIG_FILE}
EOF
}

export -f parse_options __validate_selection __usage
