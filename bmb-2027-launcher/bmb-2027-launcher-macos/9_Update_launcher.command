#!/bin/bash
# 9_Update_launcher.command - Update the BMB Lin4Neuro launcher itself.
# Finder starts this in the user's home directory, so the script directory has
# to be resolved explicitly before anything else.

cd "$(dirname "$0")" || exit 1
exec /bin/bash "./lib/update_launcher.sh"
