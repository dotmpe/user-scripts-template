# Default copy/symlinker setting for template project.
# Copy to etc/ or .local/etc for project customization.
#
# Copyright (c) 2026 .mpe  <me@dotmpe.com>
#
# Distributed under terms of the MIT license.

# Copies (standard files, and tagged stand-ins or generated artefacts)
us_skeleton_copy=(

  ./default.do
  ./.gitignore
  ./.markdownlint.yaml
  ./.shellcheckrc
  ./.yamllint.yaml

  # TODO: a configurator really should be able to help setup the whole project
  #
  # ./LICENSE+license
  # ./.local/etc/LICENSE+licence.head

  # ./README+boilerplate.md
  # ./doc/README+boilerplate.md
  # ./doc/CONVENTIONS+boilerplate.md

  ./.github/workflows/ci.yml
  ./tool/local/ubuntu_ci_install.bash
  ./tool/local/ci_run.bash
)

# Symlinks (use latest local version always, and don't leave copies)
us_skeleton_symlink=(
  ./tool/local/exec/aider.sh
)

# XXX: uc_skeleton is not used
uc_skeleton_symlink=(
  ./tool/local/exec/aider.sh
# TODO: move other run- links into new uc config set
  # run-{dckr,envd,ldr,linkml}
  # us-pp list-metadata
)

# TODO: apply a configurable sequence of features, instead of an script-hardcoded outline
uc_configure_build_steps=(
  config
  build
)

uc_configure_features=(

  us-skeleton-copy
  us-skeleton-symlink

  uc-diag
  uc-xredo-common
  uc-xredo-inc
  uc-xredo-schema
  uc-xredo-selectmap
  xredo-build-package-namemap
  xredo-build-ns1-src
  xredo-build-linkml-schema
  xredo-test

  us-redo-build-config
  us-redo-build-env
  #us-project-license
)
#xredo_build_groups=( common us-src bashunit linkml )

# Id: user_script_template         vim:set ft=bash sw=2 sts=2 et:
