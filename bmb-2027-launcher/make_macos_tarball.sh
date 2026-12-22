#!/bin/bash
# make_macos_tarball.sh - Build bmb-2027-launcher-macos.tar.gz for distribution.
#
# Participants fetch the archive with curl and unpack it with tar (see
# INSTALL_macos.md). Neither sets com.apple.quarantine, so Gatekeeper never
# blocks the .command files - but only if the archive itself carries no
# extended attributes. macOS tar stores them by default (as ._* entries), and
# this folder lives in Dropbox, which tags every file with com.dropbox.attrs.
# The files are therefore copied without attributes into a staging directory,
# given fixed permissions and packed from there.
#
# VERSION.txt and README.txt are generated into the archive (see
# release_common.sh); they are never written into the source folder.
#
# Normally run through make_release.sh, which builds all archives with the
# same version. Runs on macOS or Linux, from anywhere:  ./make_macos_tarball.sh

set -euo pipefail

NAME="bmb-2027-launcher-macos"
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/$NAME"
OUT="$HERE/$NAME.tar.gz"

[ -d "$SRC" ] || { echo "not found: $SRC" >&2; exit 1; }

# shellcheck source=release_common.sh
. "$HERE/release_common.sh"
release_init

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

release_copy_clean "$SRC" "$STAGE/$NAME"
release_write_files "$STAGE/$NAME" macos
release_fix_modes "$STAGE/$NAME"
release_tar_gz "$OUT" "$STAGE" "$NAME"
release_verify_tar_gz "$OUT" "$NAME"

echo "OK: $OUT ($(du -h "$OUT" | cut -f1 | tr -d ' '), version $RELEASE_VERSION, commit $RELEASE_COMMIT)"
echo "sha256: $(release_sha256 "$OUT")"
