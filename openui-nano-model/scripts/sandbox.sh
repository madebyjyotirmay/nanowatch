#!/bin/zsh
# Runs a command with no internet access, and with writes limited to this project and temp folders.
# Python packages are checked before they are installed; this contains whatever a check can miss.
# Reading SSH, cloud and browser secrets and the keychain is blocked too.
ROOT=${0:A:h:h}
exec /usr/bin/sandbox-exec -p "(version 1)(allow default)
(deny network*)(allow network* (local ip \"localhost:*\"))(allow network-outbound (remote ip \"localhost:*\"))
(deny file-write*)(allow file-write* (subpath \"$ROOT\") (subpath \"/private/tmp\") (subpath \"/private/var/folders\") (subpath \"/dev\"))
(deny file-read* (subpath \"$HOME/.ssh\") (subpath \"$HOME/.aws\") (subpath \"$HOME/.gnupg\") (subpath \"$HOME/.config\") (subpath \"$HOME/Library/Keychains\")
  (subpath \"$HOME/Library/Application Support/Google\") (subpath \"$HOME/Library/Cookies\") (subpath \"$HOME/Library/Safari\") (literal \"$HOME/.zsh_history\"))" \
  env HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1 HF_HOME=$ROOT/.hf "$@"
