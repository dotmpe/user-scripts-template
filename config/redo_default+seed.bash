
# The main "lifecycle" of, or build sequence for the project
#xredo_all_targets=( @config @build @test @check )

# Sub-steps for @build
#xredo_build_targets=( @build:ns1 @build:schema )

#xredo_default_opts=( -j"${XREDO_CORES:?}" -k )

declare -gA \
xredo_ext_langmap=()

declare -gA \
xredo_target_keymap=(
  [build]=xredo-build
  [config]=xredo-config
  [dist]=xredo-dist
  [check]=xredo-check
  [env]=xredo-env
  [env:build]=xredo-env-build
  [pack]=xredo-pack
  [source]=xredo-source
  [srcals]=xredo-srcals
  [test]=xredo-test
)

[[ ! -s .local/cache/redo_sources.bash ]] ||
  \builtin . .local/cache/redo_sources.bash

# Id: redo_default+seed                          vim:set ft=bash sw=2 sts=2 et:
