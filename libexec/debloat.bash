# shellcheck source=libexec/constants.bash
source "${BASH_SOURCE[0]%/*}/constants.bash"
# shellcheck source=libexec/helpers.bash
source "${BASH_SOURCE[0]%/*}/helpers.bash"
# shellcheck source=libexec/config.bash
source "${BASH_SOURCE[0]%/*}/config.bash"
# shellcheck source=libexec/options.bash
source "${BASH_SOURCE[0]%/*}/options.bash"
# shellcheck source=libexec/modules.bash
source "${BASH_SOURCE[0]%/*}/modules.bash"

function __debloat {
  parse_options "$@"
  __load_config || return 1
  __load_modules
  if (( __LIST )); then
    __list_modules
    return 0
  fi
  __run_modules
}

export -f __debloat
