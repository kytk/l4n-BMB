#!/bin/bash
# rsync_launcher.sh - Upload the three launcher archives to the web server.
#
#   ./rsync_launcher.sh -n    show what would be uploaded (dry run)
#   ./rsync_launcher.sh       upload
#
# Build the archives with make_release.sh first. Push the image before
# uploading a launcher that needs it. Nothing is deleted on the server.

set -euo pipefail

DEST="${DEST:-ubuntu@lin4neuro.net:/data/bmb-2027-launcher/}"

HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=release_common.sh
. "$HERE/release_common.sh"

opts=(-tvz --chmod=F644)
case "${1:-}" in
    "") ;;
    -n|--dry-run) opts+=(--dry-run) ;;
    *) sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac

files=()
for a in $RELEASE_ARCHIVES; do
    [ -f "$HERE/$a" ] || release_fail "$a not found - run make_release.sh first"
    files+=("$HERE/$a")
done

# All three must come from the same make_release.sh run.
versions="$(release_built_versions | sort -u)"
[ "$(printf '%s\n' "$versions" | grep -c .)" -eq 1 ] || \
    release_fail "the archives have different versions: $(echo $versions)"

echo "version : $versions"
echo "to      : $DEST"
echo
rsync "${opts[@]}" "${files[@]}" "$DEST"
