# shellcheck shell=bash
# release_common.sh - Shared by make_release.sh, make_macos_tarball.sh,
# make_windows_zip.sh and make_linux_tarball.sh. Not meant to be run on its own.
#
# Runs on macOS and on Linux. Differences are kept in the helpers at the end
# (copying without extended attributes, packing a tar.gz).
#
# The version is the build date, YYYY.MM.DD, with .2, .3, ... for a second or
# third build on the same day. make_release.sh decides it once and exports
# RELEASE_VERSION / RELEASE_BUILT / RELEASE_COMMIT, so that all archives carry
# the same values; a make_*.sh run on its own fills them in itself.

# Where the archives are published (our own web site). Shown in README.txt and
# VERSION.txt, and used by the one-liners in INSTALL_*.md - keep them in sync.
RELEASE_URL="https://www.lin4neuro.net/bmb-2027-launcher"   # ASCII only (goes into VERSION.txt)

# Directory of the launcher sources (this file lives next to them).
RELEASE_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# The three archives make_release.sh builds, relative to RELEASE_HERE.
RELEASE_ARCHIVES="bmb-2027-launcher-macos.tar.gz bmb-2027-launcher-windows.zip bmb-2027-launcher-linux.tar.gz"

release_fail() { echo "NG: $*" >&2; exit 1; }

# The image configured in the three launchers. They must agree.
release_image() {
    local mac win lin
    mac="$(sed -n 's/^IMAGE_REPO="\(.*\)".*/\1/p; s/^IMAGE_TAG="\([^"]*\)".*/:\1/p' "$RELEASE_HERE/bmb-2027-launcher-macos/lib/common.sh" | tr -d '\n')"
    lin="$(sed -n 's/^IMAGE_REPO="\(.*\)".*/\1/p; s/^IMAGE_TAG="\([^"]*\)".*/:\1/p' "$RELEASE_HERE/bmb-2027-launcher-linux/lib/common.sh" | tr -d '\n')"
    win="$(sed -n "s/^\$Script:ImageRepo *= *'\(.*\)'.*/\1/p; s/^\$Script:ImageTag *= *'\(.*\)'.*/:\1/p" "$RELEASE_HERE/bmb-2027-launcher-windows/lib/common.ps1" | tr -d '\n')"
    if [ -z "$mac" ] || [ "$mac" != "$win" ] || [ "$mac" != "$lin" ]; then
        release_fail "image differs between macOS ($mac), Windows ($win) and Linux ($lin) - see the lib/common.* files"
    fi
    printf '%s' "$mac"
}

# The "version:" line of a VERSION.txt read from stdin.
release_read_version() {
    sed -n 's/^version:[[:space:]]*//p' | tr -d '\r' | head -1
}

# Versions of the archives already built here (one per line, may be empty).
# There is no release list to ask (the archives are put on the web site by
# hand), so the previous build in this folder is what "already used" means.
release_built_versions() {
    local a
    for a in $RELEASE_ARCHIVES; do
        [ -f "$RELEASE_HERE/$a" ] || continue
        case "$a" in
            *.zip)    unzip -p "$RELEASE_HERE/$a" VERSION.txt 2>/dev/null ;;
            *.tar.gz) tar -xzOf "$RELEASE_HERE/$a" "${a%.tar.gz}/VERSION.txt" 2>/dev/null ;;
        esac | release_read_version
    done
}

# Today's date, or the number after the highest one an archive here has for
# today (date, date.2, date.3, ...). Never a lower free one: 9_Update_launcher
# only installs a version that is newer than the participant's.
release_next_version() {
    local base v n max=0
    base="$(date +%Y.%m.%d)"
    for v in $(release_built_versions); do
        case "$v" in
            "$base")   n=1 ;;
            "$base".*) n="${v##*.}" ;;
            *)         continue ;;
        esac
        [ "$n" -gt "$max" ] && max="$n"
    done
    if [ "$max" -eq 0 ]; then printf '%s' "$base"; else printf '%s' "$base.$((max + 1))"; fi
}

# The download URLs in the launchers (9_Update_launcher) and in INSTALL_*.md
# must be the ones the archives are published at.
release_check_urls() {
    local o url f
    for o in macos linux windows; do
        url="$RELEASE_URL/bmb-2027-launcher-$o"
        case "$o" in
            windows) url="$url.zip";    f="lib/common.ps1" ;;
            *)       url="$url.tar.gz"; f="lib/common.sh" ;;
        esac
        for f in "bmb-2027-launcher-$o/$f" "INSTALL_$o.md"; do
            grep -qF "$url" "$RELEASE_HERE/$f" || release_fail "$f does not have the download URL $url"
        done
    done
}

# Fill in RELEASE_* if make_release.sh did not.
release_init() {
    release_check_urls
    : "${RELEASE_VERSION:=$(release_next_version)}"
    : "${RELEASE_BUILT:=$(date '+%Y-%m-%d %H:%M %Z')}"
    if [ -z "${RELEASE_COMMIT:-}" ]; then
        if RELEASE_COMMIT="$(git -C "$RELEASE_HERE" rev-parse --short HEAD 2>/dev/null)"; then
            # Untracked files count: a launcher folder that was never committed
            # cannot be reproduced from the commit either.
            if [ -n "$(git -C "$RELEASE_HERE" status --porcelain -- . 2>/dev/null)" ]; then
                RELEASE_COMMIT="$RELEASE_COMMIT (dirty)"
            fi
        else
            RELEASE_COMMIT="unknown"
        fi
    fi
    RELEASE_IMAGE="$(release_image)"
    export RELEASE_VERSION RELEASE_BUILT RELEASE_COMMIT RELEASE_IMAGE
}

# Write VERSION.txt and README.txt into <dir> for <platform> (macos|windows|linux).
#
# VERSION.txt is ASCII only, so that bash 3.2, PowerShell 5.1 and Notepad all
# read it the same way; the launchers take the "version:" line from it.
# README.txt is for participants and is Japanese: UTF-8 without BOM and LF on
# macOS and Linux, UTF-8 with BOM and CRLF on Windows (the same rules as the
# scripts).
release_write_files() {
    local dir="$1" platform="$2" nl
    [ "$platform" = windows ] && nl=$'\r\n' || nl=$'\n'

    {
        printf 'BMB Lin4Neuro launcher (%s)%s' "$platform" "$nl"
        printf 'version: %s%s' "$RELEASE_VERSION" "$nl"
        printf 'built:   %s%s' "$RELEASE_BUILT" "$nl"
        printf 'commit:  %s%s' "$RELEASE_COMMIT" "$nl"
        printf 'image:   %s%s' "$RELEASE_IMAGE" "$nl"
        printf 'url:     %s%s' "$RELEASE_URL" "$nl"
    } > "$dir/VERSION.txt"

    local body
    body="$(sed -e "s|@VERSION@|$RELEASE_VERSION|g" \
                -e "s|@BUILT@|$RELEASE_BUILT|g" \
                -e "s|@IMAGE@|$RELEASE_IMAGE|g" \
                -e "s|@URL@|$RELEASE_URL|g" \
                "$RELEASE_HERE/templates/README-$platform.txt")"
    if [ "$platform" = windows ]; then
        { printf '\357\273\277'; printf '%s\n' "$body" | awk '{ printf "%s\r\n", $0 }'; } > "$dir/README.txt"
    else
        printf '%s\n' "$body" > "$dir/README.txt"
    fi
    chmod 644 "$dir/VERSION.txt" "$dir/README.txt"
}

release_sha256() {
    if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1"; else sha256sum "$1"; fi | cut -d' ' -f1
}

# =============================================================================
# macOS / Linux differences
# =============================================================================

release_is_mac() { [ "$(uname)" = Darwin ]; }

# Copy <src> to <dest> without extended attributes. This folder lives in
# Dropbox, which tags every file (com.dropbox.attrs on macOS,
# user.com.dropbox.attrs on Linux); a quarantine flag may be there too.
# macOS: cp -X. GNU cp -p copies mode, owner and times, but no xattrs.
release_copy_clean() {
    if release_is_mac; then
        cp -RXp "$1" "$2"
    else
        cp -Rp "$1" "$2"
    fi
    # Leftovers from Finder and from test runs of the launcher.
    find "$2" \( -name .DS_Store -o -name '._*' -o -name bmb_check_result.txt -o -name bmb_image_history.txt \) -delete
}

# Directories and scripts 755, everything else 644. The working copy may be
# anything (Dropbox can drop the executable bit); the archive must not depend
# on it.
release_fix_modes() {
    find "$1" -type d -exec chmod 755 {} +
    find "$1" -type f -exec chmod 644 {} +
    find "$1" -type f \( -name '*.command' -o -name '*.sh' \) -exec chmod 755 {} +
}

# Pack <stage>/<name> into <out>.tar.gz, owned by root, without extended
# attributes. macOS tar (bsdtar) stores xattrs as ._* entries unless told not
# to; GNU tar stores them only with --xattrs.
release_tar_gz() {
    local out="$1" stage="$2" name="$3"
    rm -f "$out"
    if release_is_mac; then
        COPYFILE_DISABLE=1 tar --no-mac-metadata --no-xattrs \
            --uid 0 --gid 0 --uname root --gname wheel \
            -czf "$out" -C "$stage" "$name"
    else
        tar --no-xattrs --no-acls --no-selinux \
            --owner=0 --group=0 --numeric-owner --sort=name \
            -czf "$out" -C "$stage" "$name"
    fi
}

# Check a tar.gz built by release_tar_gz: one top folder <name>/, no macOS
# metadata, scripts executable, the expected VERSION.txt. Prints the listing.
release_verify_tar_gz() {
    local out="$1" name="$2" list check
    list="$(tar -tvzf "$out")"
    echo "$list"
    echo
    echo "$list" | grep -q '/\._' && release_fail "AppleDouble (._*) entries in the archive"
    echo "$list" | grep -q 'DS_Store' && release_fail ".DS_Store in the archive"
    echo "$list" | grep -q 'bmb_check_result' && release_fail "bmb_check_result.txt in the archive"
    echo "$list" | grep -q 'bmb_image_history' && release_fail "bmb_image_history.txt in the archive"
    tar -tzf "$out" | grep -qv "^$name\(/\|$\)" && release_fail "entry outside $name/"
    echo "$list" | grep -E '\.(command|sh)$' | grep -qv '^-rwxr-xr-x' && release_fail "script without the executable bit"

    check="$(mktemp -d)"
    tar -xzf "$out" -C "$check"
    if release_is_mac && [ -n "$(xattr -lr "$check")" ]; then
        rm -rf "$check"
        release_fail "extended attributes survive extraction"
    fi
    if [ "$(release_read_version < "$check/$name/VERSION.txt")" != "$RELEASE_VERSION" ]; then
        rm -rf "$check"
        release_fail "VERSION.txt missing or wrong"
    fi
    rm -rf "$check"
}
