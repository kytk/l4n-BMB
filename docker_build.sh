#!/bin/bash
# Build kytk/l4n-bmb
# Usage:
#   ./docker_build.sh             build on the BASE_TAG written in the Dockerfile
#   ./docker_build.sh 261219      build on kytk/l4n-hcppipelines:261219 (to try a new base)
#
# The Dockerfile's "ARG BASE_TAG=..." stays the record of which base this
# version of the repository is built on (README "Building"). A tag given
# here only overrides it for this build, so a warning is printed when the
# two differ: change the Dockerfile too if the new base is to be kept.

set -euo pipefail

cd "$(dirname "$0")"

# The default, read from the Dockerfile so that it is written in one place
default_tag=$(sed -n 's/^ARG BASE_TAG=\([0-9]*\)$/\1/p' Dockerfile)
if [[ -z "$default_tag" ]]; then
    echo "ERROR: no 'ARG BASE_TAG=<date>' line in the Dockerfile" >&2
    exit 1
fi

base_tag=${1:-$default_tag}

# Dated tags only: "latest" would let a rebuild of the base change BMB
# results silently (CLAUDE.md)
if [[ ! "$base_tag" =~ ^[0-9]{6}$ ]]; then
    echo "ERROR: BASE_TAG must be a dated tag like 261124 (got '$base_tag')" >&2
    exit 1
fi

if [[ "$base_tag" != "$default_tag" ]]; then
    echo "WARNING: BASE_TAG=$base_tag differs from the Dockerfile ($default_tag)."
    echo "         To keep this base, change 'ARG BASE_TAG=' in the Dockerfile as well."
fi

if docker image inspect "kytk/l4n-hcppipelines:$base_tag" >/dev/null 2>&1; then
    echo "Base image: kytk/l4n-hcppipelines:$base_tag (local)"
else
    echo "Base image: kytk/l4n-hcppipelines:$base_tag (not local; pulled from Docker Hub)"
fi

# UBUNTU_MIRROR=auto: build/apt/apt-mirror.sh tries mirrors in Japan in
# order and falls back to archive.ubuntu.com (base repo LOG.md 21)
docker build --progress=plain \
  --build-arg BASE_TAG="$base_tag" \
  --build-arg UBUNTU_MIRROR=auto \
  -t kytk/l4n-bmb:latest . 2>&1 | tee build.log
