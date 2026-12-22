#!/bin/bash
# 5_Open_Terminal.command - Double-click launcher for the BMB Lin4Neuro tutorial environment.
# Opens a shell in the running container (started by 2_Start_Lin4Neuro).
# Finder starts this in the user's home directory, so the script directory has
# to be resolved explicitly before anything else.

cd "$(dirname "$0")" || exit 1
exec /bin/bash "./lib/open_terminal.sh"
