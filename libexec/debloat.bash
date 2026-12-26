# shellcheck source=libexec/constants.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/constants.bash"
# shellcheck source=libexec/helpers.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/helpers.bash"
# shellcheck source=libexec/config.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/config.bash"
# shellcheck source=libexec/options.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/options.bash"
# shellcheck source=libexec/modules.bash
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/modules.bash"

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
