#!/bin/bash
# make_release.sh - Build the three launcher archives with one version number.
#
#   ./make_release.sh              version = today (YYYY.MM.DD), or .2, .3, ...
#                                  if an archive here already has that version
#   ./make_release.sh 2026.11.23.2 version given explicitly
#
# Then test the archives (TESTING.md) and put them on the web site, at the
# RELEASE_URL in release_common.sh (the one-liners in INSTALL_*.md fetch them
# from there). Runs on macOS or Linux.

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=release_common.sh
. "$HERE/release_common.sh"

for c in zip unzip iconv xxd; do
    command -v "$c" >/dev/null 2>&1 || release_fail "$c is needed"
done

# --- version -----------------------------------------------------------------

if [ $# -ge 1 ]; then
    RELEASE_VERSION="$1"
    echo "$RELEASE_VERSION" | grep -Eq '^[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$' || \
        release_fail "version must look like 2026.11.23 or 2026.11.23.2"
fi

release_init   # fills in RELEASE_VERSION (if not given), RELEASE_BUILT, RELEASE_COMMIT, RELEASE_IMAGE

echo "version : $RELEASE_VERSION"
echo "built   : $RELEASE_BUILT"
echo "commit  : $RELEASE_COMMIT"
echo "image   : $RELEASE_IMAGE"
echo "url     : $RELEASE_URL"
echo

case "$RELEASE_URL" in
    *REPLACE-ME*) echo "Note: RELEASE_URL in release_common.sh is still a placeholder."; echo ;;
esac

# An archive built from uncommitted files cannot be traced back to a commit.
case "$RELEASE_COMMIT" in
    *dirty*|unknown)
        echo "The launcher folder has changes that are not committed:"
        git -C "$HERE" status --short -- . 2>/dev/null | sed 's/^/    /' | head -20
        echo
        printf 'Build anyway? [y/N] '
        read -r reply
        case "$reply" in [yY]*) ;; *) echo "Cancelled. Commit first, then run again."; exit 1 ;; esac
        echo
        ;;
esac

# --- build ---------------------------------------------------------------------

echo "=== macOS ======================================================================"
# Called through bash: Dropbox can drop the executable bit.
/bin/bash "$HERE/make_macos_tarball.sh"
echo
echo "=== Windows ===================================================================="
/bin/bash "$HERE/make_windows_zip.sh"
echo
echo "=== Linux ======================================================================"
/bin/bash "$HERE/make_linux_tarball.sh"
echo

cat <<MSG
Built launcher $RELEASE_VERSION:
MSG
for a in $RELEASE_ARCHIVES; do
    printf '    %-36s %s\n' "$a" "$(release_sha256 "$HERE/$a")"
done
cat <<MSG

Next:
    1. Test the archives (TESTING.md).
    2. Upload them to $RELEASE_URL/
MSG
