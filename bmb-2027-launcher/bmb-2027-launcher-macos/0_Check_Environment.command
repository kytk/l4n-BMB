#!/bin/bash
# 0_Check_Environment.command - Double-click launcher for the BMB Lin4Neuro tutorial environment.
# Finder starts this in the user's home directory, so the script directory has
# to be resolved explicitly before anything else.

cd "$(dirname "$0")" || exit 1
exec /bin/bash "./lib/check_environment.sh"
