#!/bin/sh
# Point apt at an Ubuntu mirror from UBUNTU_MIRROR during docker build
# Author: K. Nemoto
# Version: 2.1.0
#
# Usage (inside a RUN that has ARG UBUNTU_MIRROR in scope):
#   sh apt-mirror.sh on    save sources.list, archive.ubuntu.com -> mirror
#   sh apt-mirror.sh off   restore the saved sources.list
# In between, apt does not fetch the Contents indexes (see no_contents).
#
# UBUNTU_MIRROR:
#   (empty, the default)   sources.list is not touched: archive.ubuntu.com
#   auto                   try the mirrors in AUTO_MIRRORS below, in order
#   URL [URL ...]          try these mirrors (http:// or https://), in order
#
# "on" uses the first mirror that answers, and falls back to
# archive.ubuntu.com with a warning when none does: a mirror only makes the
# build faster, so a mirror that is down must not stop it. The mirror is
# chosen inside the RUN, so the cache key is the value of UBUNTU_MIRROR, not
# the mirror that was picked: a mirror going down does not invalidate the
# cache (unlike mirror://mirrors.ubuntu.com, which was rejected for that).
#
# Only archive.ubuntu.com is replaced; security.ubuntu.com stays, since
# mirrors can lag behind on security updates.
#
# An https:// mirror keeps HTTP caches on the way (some networks serve stale
# or truncated files over HTTP, which apt reports as "Hash Sum mismatch") out
# of the build. ubuntu:22.04 has no ca-certificates, so when it is missing
# that one package is installed over HTTP from the same mirror first.

set -e

list=/etc/apt/sources.list
saved=/tmp/sources.list.orig
probe=/tmp/apt-mirror-probe.list

# apt-file (in l4n-hcppipelines) makes every apt-get update fetch the Contents
# indexes as well: over 700 MB, which only "apt-file search" reads and which
# took up to 17 minutes in one RUN on a slow mirror. "on" turns them off in
# this file and "off" empties it, so the finished image keeps apt-file's own
# setting. apt-get install never uses them. 99: read after 50apt-file.conf.
# The legacy target is apt-file's fallback, fetched if only the first is off.
no_contents=/etc/apt/apt.conf.d/99apt-mirror-no-contents

# Mirrors in Japan for UBUNTU_MIRROR=auto, all serving both http and https
AUTO_MIRRORS="https://ftp.riken.jp/Linux/ubuntu
https://ftp.udx.icscoe.jp/Linux/ubuntu
https://ftp.jaist.ac.jp/pub/Linux/ubuntu
https://linux.yz.yamagata-u.ac.jp/ubuntu
https://ftp.tsukuba.wide.ad.jp/Linux/ubuntu"

# Fail fast on a mirror that does not answer. apt's defaults (120 s timeout,
# retries) let a dead mirror hold up every RUN for a long time.
PROBE_OPTS="-o Acquire::http::Timeout=10 -o Acquire::https::Timeout=10 -o Acquire::Retries=0"

# shellcheck disable=SC1091
. /etc/os-release

# Fetch the index of "<codename> main" only, from one source line (about
# 2 MB instead of about 50 MB for the whole sources.list). --error-on=any
# turns a failed fetch into a failure; without it apt-get update only warns,
# and the build stopped later at "Package 'ca-certificates' has no
# installation candidate".
# $1: the deb line
probe_update() {
    echo "$1" > "${probe}"
    # shellcheck disable=SC2086
    apt-get update --error-on=any ${PROBE_OPTS} \
      -o Dir::Etc::SourceList="${probe}" -o Dir::Etc::SourceParts=-
}

# Switch sources.list to one mirror if it answers. Returns 1 otherwise, with
# sources.list left as saved.
# $1: the mirror URL
try_mirror() {
    mirror="${1%/}"
    host_path="${mirror#*://}"
    case "${mirror}" in
    http://* | https://*) ;;
    *)
        echo "apt-mirror: skipping '${mirror}': must start with http:// or https://" >&2
        return 1
        ;;
    esac

    case "${mirror}" in
    https://*)
        if [ ! -e /etc/ssl/certs/ca-certificates.crt ]; then
            # shellcheck disable=SC2086
            probe_update "deb http://${host_path}/ ${VERSION_CODENAME} main" &&
            apt-get install -y --no-install-recommends ${PROBE_OPTS} \
              -o Dir::Etc::SourceList="${probe}" -o Dir::Etc::SourceParts=- \
              ca-certificates || return 1
        fi
        ;;
    esac
    probe_update "deb ${mirror}/ ${VERSION_CODENAME} main" || return 1

    cp "${saved}" "${list}"
    sed -i "s|http://archive.ubuntu.com/ubuntu/|${mirror}/|g" "${list}"
    echo "apt-mirror: apt uses the mirror ${mirror}"
}

case "$1" in
on)
    cat > "${no_contents}" <<'EOC'
Acquire::IndexTargets::deb::Contents-deb::DefaultEnabled "false";
Acquire::IndexTargets::deb::Contents-deb-legacy::DefaultEnabled "false";
EOC
    [ -n "${UBUNTU_MIRROR}" ] || exit 0
    if [ "${UBUNTU_MIRROR}" = auto ]; then
        candidates="${AUTO_MIRRORS}"
    else
        candidates="${UBUNTU_MIRROR}"
    fi
    cp "${list}" "${saved}"
    for m in ${candidates}; do
        echo "apt-mirror: trying ${m}"
        if try_mirror "${m}"; then
            rm -f "${probe}"
            exit 0
        fi
        echo "apt-mirror: ${m} did not answer" >&2
    done
    rm -f "${probe}"
    echo "apt-mirror: WARNING: no mirror answered; apt keeps archive.ubuntu.com" >&2
    ;;
off)
    : > "${no_contents}"
    [ -n "${UBUNTU_MIRROR}" ] || exit 0
    mv "${saved}" "${list}"
    ;;
*)
    echo "Usage: $0 on|off" >&2
    exit 2
    ;;
esac
