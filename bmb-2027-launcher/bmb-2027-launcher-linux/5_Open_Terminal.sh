#!/bin/bash
# 5_Open_Terminal.sh - BMB Lin4Neuro launcher (Linux). Run from a terminal:
#   bash 5_Open_Terminal.sh
# Opens a shell in the running container (started by 2_Start_Lin4Neuro_*).
# The lib scripts locate common.sh from $0 themselves.

exec /bin/bash "$(dirname "$0")/lib/open_terminal.sh" "$@"
