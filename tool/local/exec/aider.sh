#!/usr/bin/env bash
#
# Copyright (c) 2026 .mpe  <me@dotmpe.com>
#
# Distributed under terms of the MIT license.
set -euo pipefail
shopt -s nullglob
IFS=$' \t\n'

if [[ ! ${UC_ENV_CONFIG_PID:+ne} ]]; then
  : "${US_SKELETON_DIR:=/src/local/user-scripts-template+dev}"
  PATH+=:"${US_SKELETON_DIR:?}/tool/local:${PWD}/tool/local"
  export PATH
  export UC_ETC_PATH="${PWD}/.local/etc:${US_SKELETON_DIR:?}/.local/etc:${PWD}/etc:${US_SKELETON_DIR:?}/etc"
fi

LOCAL_SEED_ENV=env.sh
LOCAL_ENV=default.bash
LLM_CONF=uc_llm_conf.bash

for var in LOCAL_{,SEED_}ENV LLM_CONF; do
  _=$( PATH=$UC_ETC_PATH \builtin command -v "${!var:?Expected $var env}" ) &&
  printf -v "${var}_FILE" '%s' "$_"
  [[ ! -s "$_" || ! -r "$_" ]] || \builtin . "$_"
  declare -x "${var}"{,_FILE}
done

\builtin . setup_common.bash

\builtin command aider \
  --no-show-release-notes --no-gitignore \
  --no-auto-commits \
  --no-dirty-commits \
  --no-attribute-author \
  --vim \
  --attribute-commit-message-author \
  --input-history-file .local/user/data/input/aider.input.history \
  --chat-history-file .local/user/data/chat/aider.chat.history.md \
  --config $HOME/.local/share/dotfiles/etc/aider/aider.conf.yml \
  --model "${model:?}"

# Id: aider                                      vim:set ft=bash sw=2 sts=2 et:
