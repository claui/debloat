# shellcheck source=libexec/helpers.bash
source "${BASH_SOURCE[0]%/*}/helpers.bash"
# shellcheck source=libexec/config.bash
source "${BASH_SOURCE[0]%/*}/config.bash"

# Module contract (libexec/modules/<name>.bash, independently sourcable):
#   __mod_<name>_available  gate: 0 iff the target bloat is present
#   __mod_<name>_run        0 = cleaned, 3 = skipped for safety, else failure
# Dashes in module names become underscores in function names.
#
# All libexec files locate their siblings via ${BASH_SOURCE[0]%/*}, so they
# must be sourced through a path containing a slash (./foo.bash,
# libexec/foo.bash, or an absolute path). Bare-name sourcing from the file's
# own directory (source foo.bash) is NOT supported: the expansion degenerates
# and the sibling sources fail with "Not a directory".

# Absolutized at source time: __load_modules runs later, when the cwd may
# have changed (bin/debloat popd's before calling __debloat). Exported so the
# exported __load_modules also works in child shells.
__MODULES_DIR="$(CDPATH='' cd -- "${BASH_SOURCE[0]%/*}/modules" && pwd)"
export __MODULES_DIR

function __load_modules {
  local mod
  for mod in "${__MODULES[@]}"; do
    # shellcheck source=libexec/modules/firefox.bash
    source "${__MODULES_DIR}/${mod}.bash"
  done
}

# Print the selected modules in hard-coded order, one per line.
# --only selects explicitly (overriding config enablement); otherwise
# config-disabled modules drop out unless named in --with. --without
# always wins.
function __select_modules {
  local m
  for m in "${__MODULES[@]}"; do
    if [[ -n "${__ONLY}" ]]; then
      __in_list "${m}" "${__ONLY}" || continue
    else
      __module_enabled "${m}" || __in_list "${m}" "${__WITH}" || continue
    fi
    __in_list "${m}" "${__WITHOUT}" && continue
    printf '%s\n' "${m}"
  done
}

# The sweep. Continues past failing modules (topgrade-style), then prints
# a summary. Exits non-zero iff at least one module failed; skipped
# modules (absent target, or a safety skip) are not failures.
function __run_modules {
  local m rc selected
  local -A result=()
  local -a failed=()
  selected="$(__select_modules)"
  __FREED_MIB=0
  if [[ -z "${selected}" ]]; then
    echo 'No modules selected; nothing to do.'
    return 0
  fi
  while read -r m; do
    printf '\n── %s ──\n' "${m}"
    if ! "__mod_${m//-/_}_available"; then
      echo 'skipped: target not present'
      result["${m}"]=skipped
      continue
    fi
    if "__mod_${m//-/_}_run"; then
      result["${m}"]=ok
    else
      rc=$?
      if (( rc == 3 )); then
        result["${m}"]=skipped
      else
        result["${m}"]=failed
        failed+=("${m}")
      fi
    fi
  done <<< "${selected}"
  printf '\n── summary ──\n'
  while read -r m; do
    printf '%-14s %s\n' "${m}" "${result[${m}]}"
  done <<< "${selected}"
  printf 'freed ~%s MiB total\n' "${__FREED_MIB}"
  df -h / | awk 'NR==2 {print "root volume now: " $4 " free (" $5 " used)"}'
  (( ${#failed[@]} == 0 ))
}

function __list_modules {
  local m state presence
  printf '%-14s %-9s %-8s %s\n' MODULE CONFIG TARGET DESCRIPTION
  for m in "${__MODULES[@]}"; do
    if __module_enabled "${m}"; then state=enabled; else state=disabled; fi
    if "__mod_${m//-/_}_available"; then presence=present; else presence=absent; fi
    printf '%-14s %-9s %-8s %s\n' "${m}" "${state}" "${presence}" "${__MODULE_DESC[${m}]}"
  done
}

export -f __load_modules __select_modules __run_modules __list_modules
