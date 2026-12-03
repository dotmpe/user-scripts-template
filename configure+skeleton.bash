#!/usr/bin/env bash
#
# configure.sh - Configure (existing or new) worktree from template project
#
# The canonical source of this script exists at configure+skeleton.bash; the
# local file may be a copy or derived version[*]. This is a stand-alone script;
# all functions are inline.
#
# [*] See +User-Scripts-Template's base skeleton
#   <https://github.com/user-tools/user-scripts-template>
#
# Copyright (c) 2026 .mpe  <me@dotmpe.com>
#
# Distributed under terms of the MIT license.
#
set -eETuCo pipefail
shopt -s failglob
IFS=$' \t\n'

:ignore() { "${@}" || :; }
:pass() { return; }
:sh-fun() { :pass "$(declare -F "${1:?}" 2>/dev/null)"; }

# Variables to default, to default+export, and overrides to set+export
declare -ga env_{local,exports,overrides}

# Flags and default patterns for local sequence, and global path key lookup
declare -gA env_localtype env_localdefault env_pathmap

us_configure_pre=User-Script.Configure.

# NOTE: would like to track var val, and render a proper config listing with
# inline variables, not a a list of plain paths; but this is not the way to
# get there yet.

User-Script.Configure.dump-vars-with-defaults() {
  local -n _Seq=${1} _Key="${1}[i]" _Def="${2}[i]" _PathKey='env_pathmap[$path]'
  local i path
  if [[ ! ${_Seq[*]:+set} ]]; then
    echo "No such sequence ${1@Q}"
    return 1
  fi

  for (( i = 0; i < ${#_Seq[@]}; i++ )); do
    if [[ ${_Def:+set} ]]; then
      printf ': "${%s:="%s"}"\n' "$_Key" "$_Def"
    else
      path=${!_Key}
      if [[ ${_PathKey:+set} ]]; then
        printf ': "${%s:="${%s:?}}"\n' "$_Key" "${_PathKey}"
      else
        printf ': "${%s:=%s}"\n' "$_Key" "${path@Q}"
      fi
    fi
  done
}

User-Script.Configure.dump-local() {
  local -n _Kind="env_localtype[\"\$key\"]"
  local -n _Def="env_localdefault[\"\$key\"]"
  local -n _PathKey='env_pathmap[$_Val]'
  local key

  for key; do
    local -n _Val=$key
    if [[ ! ${_Kind:+set} ]]; then
      : "${_Val?"$(us_und "No value or type for unset key ${key@Q}" "$FUNCNAME" "$@" -- env_{local{type,default},pathmap})"}"
      : "${_Val@A}"
      : " ${_%%"="*}"
      : "${_%" $key"}"
      : "${_#" "}"
      : "${_#declare -}"
      _Kind=${_:--}
    fi

    # XXX: bash does not complain, but not all kinds make sense.
    # Ie. -xn or -xa:
    # -n requires reinitialization, only x flag is 'inherited';
    # and -x on -a is silently ignored.
    case "$_Kind" in
      ( *n* )
          printf 'declare -g%s %s=%s\n' "$_Kind" "$key" "${_Def@Q}"
        ;;
      # XXX: experiment with custom kinds; type combo 'an' is not used currently
      #( an ) printf 'declare -a %s\n' "$key"
      #    local -n _Key="${_Def}"
      #    printf '%s+=(\n%s\n)\n' "$key" "$(
      #        for (( i = 0; i < ${#_Val[@]}; i++ )); do
      #          printf '  [%s]=%s\n' "${_Key[i]@Q}" "${_Val[i]@Q}"
      #        done)"
      #  ;;
      ( *a* ) printf 'declare -g%s %s\n' "$_Kind" "$key"
          printf '%s+=(\n%s\n)\n' "$key" "$(printf '  %s\n' "${_Val[@]@Q}")"
        ;;
      ( *A* ) printf 'declare -g%s %s\n' "$_Kind" "$key"
          printf '%s+=(\n%s\n)\n' "$key" "$(for k in "${!_Val[@]}"; do
            printf '  [%s]=%s\n' "${k@Q}" "${_Val[$k]@Q}"
          done)"
        ;;
      ( *r* )
          : "${_Val:-${_Def}}"
          printf 'declare -g%s %s=%s\n' "$_Kind" "$key" "${_@Q}"
        ;;
      ( x | i | l | u )
          printf 'declare -g%s %s\n' "$_Kind" "$key"
          false
        ;;
      ( - ) false
        ;;
      ( * ) >&2 echo "Unknown kind ${_Kind@Q}"
        return 1
    esac &&
      continue

    local quote
    [[ $_Kind = *i* ]] && quote=0 || quote=1
    if [[ ${_Def:+set} ]]; then
      # do not need quoting for defaults yet, need to use static
      # script anyway. # ((quote)) &&
      printf ': "${%s:="%s"}"\n' "$key" "$_Def"
    else
      : "${_Val?Undefined variable ${key@Q}}"
      if [[ ${_Val:+set} ]]; then
        if [[ ${_PathKey:+set} ]]; then
          printf ': "${%s:="${%s:?}}"\n' "$key" "${_PathKey}"
        else
          ((quote)) &&
            printf ': "${%s:=%s}"\n' "$key" "${_Val@Q}" ||
            printf ': "${%s:=%s}"\n' "$key" "${_Val}"
        fi
      else
        printf ': "${%s:=}"\n' "$key"
      fi
    fi
  done
}

User-Script.Configure.make-fileset() {
: param '~ <Seq> <Name> <Base> <Ext>'
: about 'Find name on path, make new global for result, and push name and value onto an array'
: input "${1:?Array name expected}"
: input "${2:?File base name expected}"
: input "${3:?Lookup path name expected}"
: input "${4:?Extension list name expected}"
  local -n _Seq=${1} _Names=${1}_seq
  local fname=${2}
  local -n _Lookup=${3}
  local -n _Ext=${4}
  local key=${fname//[!A-Za-z0-9_]/_}
  local path bd ext

  for bd in ${_Lookup//:/ }; do
    for ext in $_Ext; do path=$bd/$fname$ext
      [[ -f "$path" ]] || continue

      [[ ${_Seq[*]:+set} ]] && : "${#_Seq[@]}" || : 0
      ${us_configure_pre:?}make-localmap n $key "${1}[$_]"
      _Seq+=( "$path" ) _Names+=( "$key" )
      break 2
    done
  done

  [[ ${path:+set} && -f ${path} ]]
}

User-Script.Configure.make-globalkey() {
: param ' ~ <Var...>'
  local -n _Map='env_pathmap["$_Dir"]'
  local key

  for key; do
    local -n _Dir=$key
    : "${_Dir:?Path expected for ${key}}"
    _Map=$key
  done
}

User-Script.Configure.make-localmap() {
: about 'Helper to track local env key kind and default pattern'
: param ' ~ <Flag> <Name> [Template] ...'
  local name=${2:?}
  local -n _Kind='env_localtype[$name]'
  if [[ ${_Kind:+set} ]]; then
    >&2 echo "Variable already mapped: ${name}"
    return 1
  fi
  _Kind=${1:?}
  env_local+=( "$name" )
  if [[ ${3:+set} ]]; then
    local -n _Def='env_localdefault[$name]'
    _Def=${3}
  fi
}

User-Script.Configure.make-lookup() {
: param ' ~ <Dest> <Seq> <Paths...>'
: about 'Build lookup; combine seq and paths; push value to Dest and pattern to Dest_SHSTR'
  local -n _Path=${1} _Tpl=${1}_SHSTR _Bd
  local tpl=${2}
  local spec {,abs}specs
  local path {,abs}paths
  shift 2

  for _Bd in ${tpl//:/ }; do
    for spec; do
      if [[ ${spec:0:1} == : ]]; then
        local -n _Path=${spec:2}
        [[ ! -d "$_Path/" ]] ||
          absspecs+=( "\${${spec:2}}" ) abspaths+=( "$_Path" )
      elif [[ ${spec:0:1} == / ]]; then
        [[ ! -d "$spec/" ]] || absspecs+=( "$spec" ) abspaths+=( "$spec" )
      else
        [[ ! -d "$_Bd/$spec/" ]] ||
          specs+=( "\${${!_Bd}}/$spec" ) paths+=( "$_Bd/$spec" )
      fi
    done
  done
  [[ ! ${absspecs[*]:+set} ]] || specs+=( "${absspecs[@]}" )
  [[ ! ${abspaths[*]:+set} ]] || paths+=( "${abspaths[@]}" )
  IFS=:; _Tpl=${specs[*]} _Path=${paths[*]}; IFS=$' \t\n'
}

config_dump_global_raw() {
  declare -p "${@}" | sed \
    -e 's/^declare --*\([aAilnrutx]*\)/declare -g\1/' \
    -e 's/^declare -g //'
}

User-Script.Configure.context-debug-handler() {
  echo "${_f3-}███ ${_f15-}${1}${NRM-}"
  shift

  local argv
  while (($#)); do
    [[ ! ${1:+set} || ${1} == -- ]] && shift && break
    argv+=( "$1" )
    shift
  done

  local cmd
  if [[ ${argv[*]:+set} ]]; then
    cmd=${argv[0]}
    unset 'argv[0]'
    echo "${_f6-}🮙🮙🮙 ${_f8-}$cmd ${argv[*]@Q}${NRM-}"
  fi

  local -n key
  for key; do
    if [[ ${key-} ]]; then
      echo "${_f0-}▒▒▒ ${_f6-}${key@Q}${NRM-}"
    else
      echo "${_f0-}▒▒▒ ${_f8-}No value at ${_f6}${!key}${NRM-}"
    fi
  done
}

us_tenv() {
: "${NRM:=${NORMAL:=$(tput sgr0 2>/dev/null)}}"
: "${INV:=${REVERSE:=$(tput rev 2>/dev/null)}}"
: "${BLD:=${BOLD:=$(tput bold 2>/dev/null)}}"
local c
for (( c = 0; c < 16; c++ )); do
  declare -g "_f${c}=$(tput setaf ${c} 2>/dev/null)"
  declare -g "_b${c}=$(tput setab ${c} 2>/dev/null)"
done
}

us_tenv

us_deb() {
  User-Script.Configure.context-debug-handler "Debug: $1" "${@:2}" >&2
}

us_exc() {
  User-Script.Configure.context-debug-handler "Exception: $1" "${@:2}" >&2
  printf '%s' "${_f0-}" >&2
  echo "${_f7-}${1}${NRM-}"
}

us_und() {
  User-Script.Configure.context-debug-handler "Undefined: $1" "${@:2}" >&2
  printf '%s' "${_f0-}" >&2
  echo "${_f7-}${1}${NRM-}"
}

:xredo-build-package-namemap-configure() {
  : "${usertools_namemap_name:="usertools_package_namemap.bash"}"
  usertools_namemap=.local/cache/$_
  PACKAGE_NAMEMAP_YAML=$(PATH=$US_CONFIG_PATH \builtin command -v "${usertools_namemap_name%.bash}.yaml")
  if [[ -e $PACKAGE_NAMEMAP_YAML ]]; then
    xredo_build_targets+=( @package:namemap:config )
    US_NS_STATE=$usertools_namemap
  else
    >&2 echo "build config: No module/package alias name map"
  fi
  us_deb "Configured namemap" "$FUNCNAME" "$@" -- usertools_namemap{,_name} PACKAGE_NAMEMAP_YAML xredo_build_targets US_NS_STATE
}

:xredo-test-configure() {
  if [[ -d test/ ]] &&
    test=$(find test/ -maxdepth 1 -type f -print -quit) &&
    [[ ${test:+set} && -f "$test" ]]
  then
    xredo_all_targets+=( @test )
  else
    >&2 echo "build config: No project tests"
  fi
}

:xredo-build-package-linkml-schema() {
  if [[ -d var/schema/ ]] &&
    sch=$(find var/schema/ -maxdepth 1 -type f -print -quit) &&
    [[ ${sch:+set} && -f "$sch" ]]
  then
    config_path US_SCHEMA_PATH $US_CONFIGURE_NAMEPATH schema
    env_exports+=( US_SCHEMA_PATH )
    xredo_build_targets+=( @build:schema )
  else
    >&2 echo "build config: No information schema"
  fi
}

:xredo-build-package-ns1-src() {
  if [[ -d src/ ]] &&
    src=$(find src/ -maxdepth 2 -type f -print -quit) &&
    [[ ${src:+set} && -f "$src" ]]
  then
    config_path US_SRC_PATH $US_CONFIGURE_NAMEPATH src
    env_exports+=( US_SRC_PATH )

    xredo_build_targets+=( @pack:ns1 )

    if (( XREDO_CORES )); then
      xredo_build_targets+=( @pack:ns1-merge )
    fi

    xredo_build_targets+=( @build:ns0-1 )
  else
    >&2 echo "build config: No project sources"
  fi
}

config_feature() {
  case "${2}" in
  ( "${1}-"* )
    if :sh-fun ":${2}-configure"; then
      "$_"
      return
    else
      >&2 echo "Cannot configure ${2@Q} (ignored)"
    fi
  esac
}
config_dump_local() { User-Script.Configure.dump-local "$@"; }
config_dump_vars() { User-Script.Configure.dump-vars-with-defaults "$@"; }
config_file() { User-Script.Configure.make-fileset "$@"; }
config_global() { User-Script.Configure.make-globalkey "$@"; }
config_local() { User-Script.Configure.make-localmap "$@"; }
config_path() { User-Script.Configure.make-lookup "$@"; }

# Provision to set (override) any env/variable assignment from arguments, using `declare`
while [[ ${1:+set} && ${1} == *=* ]]; do
  \builtin declare "$1"
  env_overrides+=( "${1%%=*}" )
  shift
done

# Provision to source global or local script, to seed/preinit project settings
for US_LOCAL_ENV in \
  "${US_LOCAL_ENV:-.env.sh}" \
  .local/config/env_${ENV_NAME:-default}.bash \
  config/env_${ENV_NAME:-default}.bash
do [[ -e "$US_LOCAL_ENV" ]] || continue
  \builtin . "$US_LOCAL_ENV"
done

declare vflag
if [[ ${DEBUG:+set} && ${DEBUG} -ne 0 && ( ! ${VERBOSE:+set} || ${VERBOSE} -ne 0 ) ]]; then
  vflag=v
fi

# Determine context: get skeleton dir, configure script's name plus tag

if [[ $0 == /dev/stdin || $0 == bash ]]; then
  : "${US_CONFIGURE_SCRIPT:=configure+skeleton}"
else
  : "${0##*/}"
  US_CONFIGURE_SCRIPT="${_%.bash}"
fi

: "${GIT_TEMPLATE_REPOSITORY:-}"
: "${_:-${US_TEMPLATE_REPOSITORY:-}}"
: "${US_CONFIGURE_REPOSITORY:=${_:-dotmpe/user-scripts-template}}"
if [[ $0 = */"$US_CONFIGURE_REPOSITORY"[+/.]* ]]; then
  # can use base directory from current script directly
  US_SKELETON_DIR=${0%"$US_CONFIGURE_SCRIPT"*}
else
  # default builtin values only
  : "${US_CONFIGURE_REPOSITORY#*/}"
  : "${_:?"$(us_und "Empty repo name" $FUNCNAME "$@" -- US_CONFIGURE_REPOSITORY)"}"
  : "${US_SKELETON_DIR:=/src/local/$_+dev}"
fi

if [[ ! -d $US_SKELETON_DIR ]]; then
  >&2 echo "${_f1-}No template to copy from (none found at ${US_SKELETON_DIR@Q})${NRM-}"
  exit 2
fi

# XXX: Provision to update current script, or use canonical script.
# To just install just this file and keep it up to date
# - copy and remove the standard +skeleton tag from the name, or
# - TODO: same as copy but using symlink, or
# - run from stream or pipe:
#
#   bash -- configure.bash < .../configure+skeleton.bash
#
if [[ ${US_CONFIGURE_SCRIPT%%+*} == configure ]]; then

  # Standard deployment rules
  US_CONFIGURE_SCRIPT_TAG="${US_CONFIGURE_SCRIPT#*+}"
  [[ $US_CONFIGURE_SCRIPT_TAG != "$US_CONFIGURE_SCRIPT" ]] &&
  case " ${US_CONFIGURE_SCRIPT_TAG//[!A-Za-z0-9_]/ } " in
    ( *" skeleton "* )
        : 'local tag + "skeleton": update copy to template version'

        # Strip +skeleton tag now
        US_CONFIGURE_NEW="$US_SKELETON_DIR/configure+skeleton.bash"
        US_CONFIGURE_LOCAL="./${US_CONFIGURE_SCRIPT/+skeleton}.bash"
        : "${US_CONFIGURE_SCRIPT_TAG/+skeleton}"
        US_CONFIGURE_SCRIPT="./configure${_:+"+$_"}"

        [[ -z "${US_CONFIGURE_LOCAL%/*}" ]] || mkdir -${vflag-}p "${US_CONFIGURE_LOCAL%/*}"

        : "$US_CONFIGURE_LOCAL"
        if ! test -e "$_"; then cp "$US_CONFIGURE_NEW" "$_"

        elif ! test -h "$_" &&
            ! diff -bqr "$US_CONFIGURE_NEW" "./$_" >/dev/null; then

          # Update configure.sh from configure+skeleton.sh and respawn this script
          printf -v cmd 'cp "%s" "%s" && exec bash "%s"' "$US_CONFIGURE_NEW" "$_" "$_"
          exec bash -c "$cmd"
          # TODO: add current script arguments as well to above fork

        elif test -h "$_"; then

          TODO
        fi
      ;;

    ( * )
      : 'with other local tag, do nothing for now'
        # probably use some assoc mapping, tag expressions to configure
        # behavior:
        # - symlink may be to configure.bash in template?
        # - copy and remove configure.bash, or never copy at all?
        # - want to cover curl-pipe scenarios as well
      ;;
  esac || US_CONFIGURE_SCRIPT_TAG=

else
  >&2 echo "Non-standard deployment, configure script left as-is"
fi

config_global US_CONFIGURE_REPOSITORY

config_local - US_SKELETON_DIR
config_local - US_CONFIGURE_SCRIPT
config_local - US_CONFIGURE_SCRIPT_TAG

# Got template basedir, establish the config lookup path to use

: "${US_CONFIGURE_NAMEPATH:=US_SKELETON_DIR:PWD}"
config_local - US_CONFIGURE_NAMEPATH

# Start the actual configuration process

config_path US_CONFIG_PATH $US_CONFIGURE_NAMEPATH .local/config config /etc/userscripts /etc/usertools
config_path US_TOOL_PATH $US_CONFIGURE_NAMEPATH tool/local

config_local x US_CONFIG_PATH $US_CONFIG_PATH_SHSTR
config_local x US_TOOL_PATH $US_TOOL_PATH_SHSTR

: "${US_SCR_EXT:=.bash .sh}"
config_local - US_SCR_EXT

: "${US_PROFILE_NAME:=ci_env.github}"
#config_local - US_PROFILE_NAME

# XXX: profile should integrate or otherwise process the skeleton seed here?
if [[ ! -e "$US_LOCAL_ENV" ]]; then
  US_LOCAL_ENV=$(PATH=$US_CONFIG_PATH \builtin command -v ${US_PROFILE_NAME}.bash) || {

    >&2 mkdir -${vflag-}p .local/config &&
    >&2 cp ${vflag:+-v} \
      "$US_SKELETON_DIR"/config/bash/${US_PROFILE_NAME}.bash \
      .local/config/${US_PROFILE_NAME}.bash &&
    US_LOCAL_ENV=$PWD/.local/config/${US_PROFILE_NAME}.bash; } &&
  \builtin . "$US_LOCAL_ENV" || {
    stat=$?
    >&2 echo "There is no US_LOCAL_ENV=${US_LOCAL_ENV@Q}"
    exit $stat
  }
fi

config_local x US_LOCAL_ENV

: "${US_ENV_NAME:=${US_ENV_DEFAULT:-dev}}"
config_local - US_ENV_NAME

: "${US_LOCAL_PROFILE_NAME:=default}"
config_local - US_LOCAL_PROFILE_NAME


for US_TEMPLATE_CONFIG in \
  "${US_TEMPLATE_CONFIG:-config/user_script_template.config.bash}" \
  .local/config/user_script_template.config.bash \
  "$US_SKELETON_DIR"/config/user_script_template.config.bash
do [[ -e "$US_TEMPLATE_CONFIG" ]] || continue; done
\builtin . "$US_TEMPLATE_CONFIG"

# First do the always-run part: go over the copy and symlink lists

#shellcheck disable=2154
for file in "${us_skeleton_copy[@]}"; do
  us_src="$US_SKELETON_DIR/${file}"
  if [[ ! -f $us_src ]]; then
    >&2 echo "No template file source ${us_src}"
    exit 1
  else
    if [[ ! -s $file ]]; then
      >&2 mkdir -${vflag-}p "${file%/*}" &&
      >&2 cp ${vflag:+-v} "$us_src" "./${file}"
    fi
  fi
done

#shellcheck disable=2154
for file in "${us_skeleton_symlink[@]}"; do
  us_src="$US_SKELETON_DIR/${file}"
  if [[ ! -e $us_src ]]; then
    >&2 echo "No template symlink destination ${us_src}"
    exit 1
  else
    if [[ ! -e ${file} ]]; then
      if [[ -h ${file} ]]; then rm "$file" || exit; fi
      >&2 mkdir -${vflag-}p "${file%/*}" &&
      >&2 ln -${vflag-}s "$us_src" "$file"
    fi
  fi
done
unset file us_src

# NOTE: the above should use a more capable core but only if installed; see
# older project setups with directives for COPY, SYMLINK, LINE, PATH, ENV, GIT
# etc.

# Now start to configure the actual project

: "${GIT_ORIGIN_URL:-$(git config --get remote.${GIT_REMOTE:-origin}.url)}"
: "${_#"${GIT_ORIGIN_NETPATH:-git@github.com:}"}"
GIT_PROJECT_REPOSITORY=${_%.git}

template_vars=(
  #GIT_TEMPLATE_REPOSITORY
  GIT_PROJECT_REPOSITORY
  US_SKELETON_DIR
)

# Configure Redo (project build targets)

: "${XREDO_CORES:=10}" 'Set to 0 to disable any (bash/redo/bashunit) parallelization'
config_local ri XREDO_CORES

if [[ -e ${XREDO_CONFIG:=.local/config/xredo_default.bash} ]]; then
  \builtin . "${XREDO_CONFIG}"
else
  >&2 echo "build config: Starting new x-redo configuration"

  xredo_all_targets=( )
  xredo_build_targets=( )

  # TODO: sketch out the schema for uc_configure_features...
  for build_step in "${uc_configure_features[@]:?}"; do
    for uc_feat in "${...[@]:?}"; do
      config_feature xredo-$build_step $uc_feat
    done
    xredo_all_targets+=( @$build_step )
  done

  # Finished build-sequence detection, write to x-redo build config file

  seed=config/redo_default+seed.bash
  [[ -s $seed ]] || seed=$US_SKELETON_DIR/$seed

  [[ -z "${XREDO_CONFIG%/*}" ]] || mkdir -${vflag-}p "${XREDO_CONFIG%/*}"

  cp "$seed" "${XREDO_CONFIG:?}" &&
  repl_all="xredo_all_targets=( ${xredo_all_targets[*]} )" &&
  repl_build="xredo_build_targets=( ${xredo_build_targets[*]} )"  &&

  ed - "${XREDO_CONFIG:?}" <<EOF
/^#xredo_all_targets=/c
$repl_all
.
/^#xredo_build_targets=/c
$repl_build
.
\$s/redo_default+seed\ /redo_default+local/
w
q
EOF
  #echo "# Generated at $(date --iso=sec), by ${0##*/} PID $$" >> "${XREDO_CONFIG:?}"

  unset seed repl_{all,build}
fi

# Configure Redo (script files)

if [[ ! -e ${XREDO_ENV:=.local/cache/xredo_env.bash} ]]; then
  >&2 echo "build config: Starting new x-redo build environment"

  declare -ga {xredo_env_{bynames,vars,files},xredo_scr_files}{,_seq}

  config_file xredo_env_files env_common US_TOOL_PATH US_SCR_EXT
  config_file xredo_env_files dsl-common US_TOOL_PATH US_SCR_EXT

  [[ ${xredo_scr_files[*]:+set} ]] && offset=${#xredo_scr_files[*]} || offset=0
  config_file xredo_scr_files build-select US_TOOL_PATH US_SCR_EXT
  config_file xredo_scr_files build_common US_TOOL_PATH US_SCR_EXT
  config_file xredo_scr_files build_schema US_TOOL_PATH US_SCR_EXT
  config_file xredo_scr_files us-bbb.ns0 US_TOOL_PATH US_SCR_EXT

  xredo_env_vars+=(
    usertools_namemap
    PACKAGE_NAMEMAP_YAML
    US_NS_STATE
  )

  config_local n BUILD_SELECT_SH build_select

  xredo_env_vars+=(
    xredo_{env,scr}_files
    "${xredo_env_files_seq[@]}"
    "${xredo_scr_files_seq[@]}"
    BUILD_SELECT_SH
  )

  [[ -z "${XREDO_ENV%/*}" ]] || mkdir -${vflag-}p "${XREDO_ENV%/*}"
  {
    echo "# Skeleton template env"
    config_dump_global_raw "${template_vars[@]}"

    echo "# Build env config and scripts"
    config_dump_local "${xredo_env_vars[@]}"
    echo . \"\${XREDO_CONFIG:=${XREDO_CONFIG:?}}\"
    echo "# Default included configuration (TODO: builtin?)"
    printf '. "${%s:?}"\n' "${xredo_env_files_seq[@]}"

    #if [[ -${ENV_NAME:-dev}- = *-dev-* ]]; then
      echo "# Local and skeleton tool/local path"
      config_dump_local US_CONFIGURE_NAMEPATH US_CONFIG_PATH US_TOOL_PATH
      echo "PATH+=:tool/local:\$US_SKELETON_DIR/tool/local"
      echo export PATH
      echo
    #fi
    echo "# Generated at $(date --iso=sec), by ${0##*/} PID $$"
  } > "${XREDO_ENV:?}"

  # Remove xredo env vars from env_local
  for (( i = ${#env_local[@]}-1; i > -1; i-- )); do
    key1=${env_local[i]}
    for key2 in "${xredo_env_vars[@]:?}" "${template_vars[@]}"; do
      if [[ $key1 == "$key2" ]]; then
        unset "env_local[$i]"
      fi
    done
  done
  unset path xredo_env_vars
fi

if [[ $US_LOCAL_ENV != /* &&
  ${GIT_PROJECT_REPOSITORY} != "${GIT_TEMPLATE_REPOSITORY}"
]]; then
  : 'leave as is'
  >&2 declare -p GIT_PROJECT_REPOSITORY GIT_TEMPLATE_REPOSITORY US_LOCAL_ENV || :
  >&2 echo "Locally configured, not updating LOCAL_ENV"
else
  : 'localize'
  # XXX: this should be config path + profile name, where profile is 'env'+'default'?
  LOCAL_ENV=.local/cache/local-env.bash
  #LOCAL_ENV=.local/config/${US_PROFILE_NAME}_${ENV_NAME-}.bash
  LOCAL_CLEAN_PATH=(
    .redo
    .local/cache
    .local/build
    "${us_skeleton_copy[@]}"
    "${us_skeleton_symlink[@]}"
  )
  LOCAL_CLEAN_VAR=(
    XREDO_{CONFIG,ENV}
    LOCAL_ENV
  )

  [[ -z "${LOCAL_ENV%/*}" ]] || mkdir -${vflag-}p "${LOCAL_ENV%/*}"
  {
    printf ': "${%s:=%s}"\n' US_SKELETON_DIR "${US_SKELETON_DIR:?}"

    echo "# Extending from configure US_LOCAL_ENV"
    printf '. "${%s:=%s}"\n' US_LOCAL_ENV "${US_LOCAL_ENV:?}"

    if [[ ${US_LOCAL_PROFILE_NAME} = default ]]; then
      echo "# Local default profile settings"
      printf ': "${%s:=%s}"\n' DEFAULT_LOCAL_ENV "${LOCAL_ENV:?}"
      config_dump_local "${env_local[@]}"
    fi
    #echo "# Env overrides and exports"
    #config_dump_local "${env_overrides[@]}" "${env_exports[@]}"

    echo 'export UC_ENV_CONFIG_PID=$$'
    echo "# Local and skeleton tool/local path"
    echo "PATH+=:tool/local:tool/local/exec"
    echo "PATH+=:\$US_SKELETON_DIR/tool/local:\$US_SKELETON_DIR/tool/local/exec"
    echo export PATH
    echo
    echo "# Reset config"
    echo 'RESET_PATHS=( '
    printf '  %q\n' "${LOCAL_CLEAN_PATH[@]}"
    for var in "${LOCAL_CLEAN_VAR[@]}"; do : "${!var:?}"; echo "  ${_@Q}"; done
    echo ')'
    cat <<'EOM'

case "${0##*/}" in local-env.bash )

  drop_paths() {
    local vflag
    if [[ ${DEBUG:+set} && ${DEBUG} -ne 0 && ( ! ${VERBOSE:+set} || ${VERBOSE} -ne 0 ) ]]; then
      vflag=v
    fi

    # TODO: builtin prompt to reset project
    case "${1-}" in ( -f | --force | --yes ) ;; ( * )
      echo "Use -f or --force to delete files"
      return 1
    esac

    rm -${vflag-}rf "${RESET_PATHS[@]:?}" &&
    echo "All resettable files dropped"
  }

  case "${1-}" in
    ( --help ) cat <<EOM_
Usage:
  default.bash --reset ...           Delete resettable paths
  default.bash --reconfigure ...     Delete paths and reconfigure

Deletes the following paths:
$(for path in "${RESET_PATHS[@]:?}"; do
    echo "  - ${path@Q}"
  done)

EOM_
;;

    ( --reconfigure ) drop_paths "${@:2}" &&
        bash "${US_SKELETON_DIR:?}/configure+skeleton.bash" &&
        redo @config
      ;;

    ( --reset ) drop_paths "${@:2}" ;;

    ( * ) >&2 echo "Unkown argument ${1@Q} ($0)"
      exit 1 ;;
  esac
esac

EOM
    echo "# Generated at $(date --iso=sec), by ${0##*/} PID $$"
  } >| "${LOCAL_ENV:?}"
  >&2 echo "Local env configured, see LOCAL_ENV=${LOCAL_ENV} --help"
fi

# TODO: improved matching and rules for local and global tag handling

# TODO: init other resources: license, docs, alt. gitignore setups

# Id: configure+skeleton+us                      vim:set ft=bash sw=2 sts=2 et:
