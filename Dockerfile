# syntax=docker/dockerfile:1

# Dockerfile for kytk/l4n-bmb
# Author: K. Nemoto
# Date: 26 Dec 2026
# Description: kytk/l4n-hcppipelines plus the tools for the Brain/MINDS Beyond
#              (BMB, "International Brain") dataset. Everything HCP Pipelines
#              needs (FreeSurfer, FSL, MCR, Workbench, HCPpipelines) comes from
#              the base image and is not touched here.
#
# Build:
#   docker build --progress=plain -t kytk/l4n-bmb:latest . 2>&1 | tee build.log
# With an Ubuntu mirror for apt (optional; "auto" tries mirrors in Japan in
# order and uses the first that answers; see build/apt/apt-mirror.sh):
#   docker build --progress=plain \
#     --build-arg UBUNTU_MIRROR=auto \
#     -t kytk/l4n-bmb:latest . 2>&1 | tee build.log
#
# Added on top of the base:
#   - bcil (RIKEN-BCIL): HCP Pipelines QC (hcppipe_qc / hcppipe_gqc), run on
#     the base image's MATLAB Runtime R2022b (MATLAB_MODE=runtime)
#   - R (CRAN, >= 4.3) with ggplot2, qcc, and jq: needed by bcil
#   - ciftiTools (R) with Workbench's wb_command set as its wb_path
#   - RStudio Desktop (build/packages/rstudio-*.deb) on that R
#   - boldlag (RIKEN-BCIL/HCPstyle-BOLDLagMappingAndCleaning, Python port)
#     in the base image's /opt/venv
#   - cuDIMOT NODDI-Watson (GPU only), built from source with CUDA 12.8 for
#     RTX 30/40/50 series, in two versions: NODDI_Watson (Dparallel 1.7e-3,
#     white matter) and NODDI_Watson_Dpar1p1 (1.1e-3, grey matter), in
#     /usr/local/cudimot
#   - bmb-scripts (this repository): bids2hcp.sh lays out a BMB BIDS session
#     as HCP Pipelines' RawData input with its hcppipe_conf.txt, and the
#     bmb_*.sh step scripts run the human pipelines from that conf
#   - the pyfix model trained on BMB HARP data, used by bmb_32_icafix.sh
#   - Octave (jammy's 6.4) for bmb_36_fmristats.sh, with FSL's etc/matlab
#     and an endsWith for Octave 6 on its path
#   - Japanese input: fcitx5 + Mozc (Ctrl+Space, or Ctrl+Shift on their own
#     for macOS), also on Apple Silicon. BMB only (the base image is
#     also used outside Japan); the desktop session's LANG becomes en_US.UTF-8
#     (LC_COLLATE=C), and Firefox does not offer to translate Japanese pages
#   - Japanese copy and paste through the noVNC clipboard: TigerVNC's Xvnc and
#     noVNC 1.3.0 instead of the base image's Xvfb + x11vnc and noVNC 1.0.0
#   - tmux, for the launcher's 2_Use_Terminal
#
# Optional Ubuntu mirror for apt during the build (build/apt/apt-mirror.sh,
# the same script as in l4n-HCPpipelines): "auto", or one or more mirror URLs
# separated by spaces, tried in order, e.g.
#   docker build --build-arg UBUNTU_MIRROR=auto ...
# Empty (the default) keeps archive.ubuntu.com, and so does a build where no
# mirror answers. Which mirror answered does not affect the cache, only the
# value does. https:// keeps HTTP caches on
# the way out of the build (some networks return broken files over HTTP,
# which apt reports as "Hash Sum mismatch"). The final image's sources.list
# is restored, so it ships with archive.ubuntu.com like the base image.

# The base is pinned to a dated tag, so that a rebuild of the base never
# changes BMB results silently. 261004: HCPpipelines v6.0.0, octave removed,
# Qt6 xcb libraries for wb_view.
ARG BASE_TAG=261226

# bcil-builder: clone bcil at a fixed commit and drop what the image does not
# need *before* COPY --from (deleting in a later layer does not shrink it).
# The v0.1.1 tag predates the MATLAB Runtime option and the prebuilt
# bin/compiled/ binaries, so a commit is pinned instead of the tag.
FROM ubuntu:22.04 AS bcil-builder
ARG BCIL_COMMIT=18fa84399670a2e8831691ebd918e98ce0c9944f
# The builder is discarded, so the mirror is left in sources.list here.
ARG UBUNTU_MIRROR=
RUN --mount=type=bind,source=build/apt/apt-mirror.sh,target=/tmp/apt-mirror.sh \
    set -ex && \
    sh /tmp/apt-mirror.sh on && \
    apt-get update && \
    apt-get install -y --no-install-recommends git ca-certificates && \
    git clone https://github.com/RIKEN-BCIL/bcil.git /usr/local/bcil && \
    cd /usr/local/bcil && \
    git checkout "$BCIL_COMMIT" && \
    # data/ is kept whole: BMB is human data only, but bcil supports macaque
    # and marmoset as well, and the image keeps that.
    rm -rf .git

# shim-builder: small library that lets Mozc work under Rosetta (Apple
# Silicon). jammy like the final image, so that it needs no newer glibc.
FROM ubuntu:22.04 AS shim-builder
ARG UBUNTU_MIRROR=
RUN --mount=type=bind,source=build/apt/apt-mirror.sh,target=/tmp/apt-mirror.sh \
    set -ex && \
    sh /tmp/apt-mirror.sh on && \
    apt-get update && \
    apt-get install -y --no-install-recommends gcc libc6-dev
COPY build/fcitx5/mozc-exe-shim.c /tmp/mozc-exe-shim.c
RUN gcc -O2 -Wall -Wextra -Werror -shared -fPIC \
      -o /mozc-exe-shim.so /tmp/mozc-exe-shim.c

# cudimot-builder: cuDIMOT NODDI-Watson built from source (build/cudimot/,
# see build_cudimot.md), against the base image's FSL so that the libraries
# the binaries link are the ones in the final image.
# - Source: SPMIC-UoN/cudimot (University of Nottingham's maintained fork,
#   also what our collaborators build). It has a fix FSL's GitLab copy lacks:
#   WatsonFunctions.h switches to the series approximation below kappa 0.4
#   (was 0.1); in between, the "exact" formula loses precision and the
#   predicted signal is off by up to 29% (kappa 0.2, Dparallel 1.1e-3).
# - The CUDA 10.2 binaries upstream distributes do not run on RTX 50 series
#   ("no kernel image is available"); CUDA 12.8 is the first to target them
#   (sm_120). CUDA (from conda-forge) is used only here: the runtime is
#   linked statically, and the host needs only the NVIDIA driver.
# - Dparallel is a compile-time constant (diffusivities.h), so the 1.1e-3
#   version is a second model, NODDI_Watson_Dpar1p1, with its own scripts
#   (Pipeline_NODDI_Watson_Dpar1p1.sh) and output (<dir>.NODDI_Watson_Dpar1p1/).
# - Watson only: Bingham adds dispersion anisotropy at the cost of two more
#   parameters, and Watson is the NODDI the literature compares to.
# - The source as built goes into /usr/local/cudimot/src (licence condition).
FROM kytk/l4n-hcppipelines:${BASE_TAG} AS cudimot-builder
ARG CUDIMOT_COMMIT=5f9e4ff1bbb8f08de1a7e25f988ed7e0b62072fd
ARG CUDIMOT_CUDA=12.8
USER root
RUN --mount=type=bind,source=build/cudimot,target=/tmp/cudimot-build \
    set -ex && \
    git clone https://github.com/SPMIC-UoN/cudimot.git /tmp/cudimot-src && \
    cd /tmp/cudimot-src && \
    git checkout "$CUDIMOT_COMMIT" && \
    CUDA_VERSION="$CUDIMOT_CUDA" \
      /tmp/cudimot-build/build.sh /tmp/cudimot-src /tmp/cudimot-build /usr/local/cudimot

FROM kytk/l4n-hcppipelines:${BASE_TAG}

# R and jq for bcil.
# - jammy's own R is 4.1.2; bcil needs >= 4.3, so R comes from CRAN's apt repo
# - R packages are binaries from Posit Package Manager at a dated snapshot, so
#   a rebuild installs the same versions (the HTTPUserAgent line is what makes
#   PPM serve Linux binaries instead of source)
# - ggQC is not installed: it was archived on CRAN on 2025-06-13 and is gone
#   from PPM. bcil's QC (hcppipe_gqc) plots with bcil_qcplot_qcc.R (qcc);
#   only the standalone bin/bcil_qcplot.R, which no script calls, needs ggQC
# - ciftiTools is not for bcil but for users' own CIFTI analysis in R. It
#   calls Workbench's wb_command, whose path build/R/Rprofile.site (appended
#   to the site Rprofile) sets for every user
# - the last three Rscript calls make the build fail here, not at QC time, if
#   a package, the wb_command path or the PNG device is missing
ARG PPM_SNAPSHOT=2026-10-01
ARG UBUNTU_MIRROR=
RUN --mount=type=bind,source=build/apt/apt-mirror.sh,target=/tmp/apt-mirror.sh \
    --mount=type=bind,source=build/R,target=/tmp/R \
    set -ex && \
    sh /tmp/apt-mirror.sh on && \
    apt-get update && \
    apt-get install -y --no-install-recommends jq && \
    wget -qO- https://cloud.r-project.org/bin/linux/ubuntu/marutter_pubkey.asc | \
      gpg --dearmor -o /etc/apt/keyrings/cran.gpg && \
    echo "deb [signed-by=/etc/apt/keyrings/cran.gpg] https://cloud.r-project.org/bin/linux/ubuntu jammy-cran40/" \
      > /etc/apt/sources.list.d/cran.list && \
    apt-get update && \
    apt-get install -y --no-install-recommends r-base-core && \
    Rscript -e 'options(HTTPUserAgent = sprintf("R/%s R (%s)", getRversion(), paste(getRversion(), R.version["platform"], R.version["arch"], R.version["os"]))); \
                install.packages(c("ggplot2", "qcc", "ciftiTools"), \
                  repos = "https://packagemanager.posit.co/cran/__linux__/jammy/'"$PPM_SNAPSHOT"'")' && \
    cat /tmp/R/Rprofile.site >> /etc/R/Rprofile.site && \
    Rscript -e 'for (p in c("ggplot2", "qcc", "ciftiTools")) library(p, character.only = TRUE)' && \
    Rscript -e 'library(ciftiTools); stopifnot(file.exists(ciftiTools.getOption("wb_path")))' && \
    Rscript -e 'f <- tempfile(fileext = ".png"); png(f); plot(1); dev.off(); stopifnot(file.size(f) > 0)' && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    sh /tmp/apt-mirror.sh off

# Octave, for bmb_36_fmristats.sh only (fMRIStats.sh --matlab-run-mode=2).
# The base removed Octave (every other HCP step runs compiled, mode 0), but
# the compiled fMRIStats of HCPpipelines v6.0.0 lacks FSL's read_avw/save_avw
# and cannot process the volume. jammy's Octave is 6.4, which lacks endsWith
# (fMRIStats_SummaryCSV.m), so build/octave/compat has one; the site
# octaverc (a link to /etc/octaverc) puts it and FSL's etc/matlab on the path
# of every user. The last line fails the build if either is not found.
RUN --mount=type=bind,source=build/apt/apt-mirror.sh,target=/tmp/apt-mirror.sh \
    --mount=type=bind,source=build/octave,target=/tmp/octave \
    set -ex && \
    sh /tmp/apt-mirror.sh on && \
    apt-get update && \
    apt-get install -y --no-install-recommends octave && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    sh /tmp/apt-mirror.sh off && \
    mkdir -p /usr/local/bmb-octave && \
    cp -r /tmp/octave/compat /usr/local/bmb-octave/ && \
    cat /tmp/octave/octaverc >> /usr/share/octave/site/m/startup/octaverc && \
    octave-cli -q --eval 'assert (exist ("read_avw") == 2 && exist ("endsWith") == 2 && endsWith ("aSTD", "STD"))'

# RStudio Desktop, on the R installed above (build/packages, not in git).
# apt resolves the .deb's dependencies (libclang-dev, libssl-dev, ...). Its
# rstudio.desktop (Categories=Development) shows up in the Development menu.
# RStudio (Electron) must run with --no-sandbox under a plain docker run:
# Chromium's sandbox needs new PID/network namespaces, and Docker allows
# neither route to them (its seccomp profile blocks user namespaces, and
# without CAP_SYS_ADMIN even the setuid chrome-sandbox fails with "Failed to
# move to new namespace"). So the .desktop entry (menu and file associations)
# and /usr/bin/rstudio (a symlink from the postinst, replaced by a wrapper)
# both add the flag. The container itself stays the isolation boundary.
ARG RSTUDIO_DEB=rstudio-2026.10.1-239-amd64.deb
RUN --mount=type=bind,source=build/apt/apt-mirror.sh,target=/tmp/apt-mirror.sh \
    --mount=type=bind,source=build/packages/${RSTUDIO_DEB},target=/tmp/packages/${RSTUDIO_DEB} \
    set -ex && \
    sh /tmp/apt-mirror.sh on && \
    apt-get update && \
    apt-get install -y --no-install-recommends /tmp/packages/${RSTUDIO_DEB} && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    sh /tmp/apt-mirror.sh off && \
    sed -i 's|^Exec=/usr/lib/rstudio/rstudio |Exec=/usr/lib/rstudio/rstudio --no-sandbox |' \
      /usr/share/applications/rstudio.desktop && \
    grep -q '^Exec=/usr/lib/rstudio/rstudio --no-sandbox ' /usr/share/applications/rstudio.desktop && \
    rm /usr/bin/rstudio && \
    printf '#!/bin/sh\nexec /usr/lib/rstudio/rstudio --no-sandbox "$@"\n' > /usr/bin/rstudio && \
    chmod 755 /usr/bin/rstudio && \
    test -x /usr/lib/rstudio/rstudio

# bcil
COPY --from=bcil-builder /usr/local/bcil/ /usr/local/bcil/
# Replaces upstream's settings.sh, which hard-codes RIKEN's paths
COPY build/bcil/settings.sh /usr/local/bcil/bcilconf/settings.sh

# cuDIMOT (NODDI-Watson, Dparallel 1.7e-3 and 1.1e-3). ldd fails the build if
# any binary is missing a library.
COPY --from=cudimot-builder /usr/local/cudimot/ /usr/local/cudimot/
RUN set -ex && \
    for f in NODDI_Watson split_parts_NODDI_Watson merge_parts_NODDI_Watson \
             NODDI_Watson_Dpar1p1 split_parts_NODDI_Watson_Dpar1p1 \
             merge_parts_NODDI_Watson_Dpar1p1 cart2spherical; do \
      if ldd /usr/local/cudimot/bin/$f | grep 'not found'; then exit 1; fi; \
    done

# boldlag into the base image's /opt/venv. /opt/venv belongs to brain, so pip
# runs as brain: files installed as root would keep brain from upgrading
# them later, and a chown afterwards would duplicate the layer.
# numpy is pinned to the base image's version (numpy >= 2.4 does not work on
# macOS), so that boldlag's dependencies cannot upgrade it.
ARG BOLDLAG_VERSION=v0.2.0
USER brain
RUN set -ex && \
    /opt/venv/bin/pip install --no-cache-dir \
      numpy==2.3.5 \
      "boldlag[web] @ git+https://github.com/RIKEN-BCIL/HCPstyle-BOLDLagMappingAndCleaning@${BOLDLAG_VERSION}" && \
    /opt/venv/bin/python -c 'import numpy; assert numpy.__version__ == "2.3.5", numpy.__version__' && \
    /opt/venv/bin/boldlag -h > /dev/null
USER root

# BMB scripts (BIDS -> HCP Pipelines input, step scripts)
COPY --chmod=755 bmb-scripts/ /usr/local/bmb-scripts/

# pyfix model for ICA-FIX, trained on BMB HARP data (pyfix 0.8.0 /
# xgboost 2.0.3; loads and classifies with the base image's FSL pyfix 0.10.0
# / xgboost 3.4.2). The legacy FIX .RData models (HARP, SRPB) are not used.
COPY build/models/HARP.pyfix_model /usr/local/bmb-models/HARP.pyfix_model

# PATH for bcil, cuDIMOT and the BMB scripts, appended to the base image's .bash_aliases
COPY build/home/bash_aliases_bmb /tmp/bash_aliases_bmb
RUN set -ex && \
    for f in /home/brain/.bash_aliases /etc/skel/.bash_aliases /root/.bash_aliases; do \
      cat /tmp/bash_aliases_bmb >> "$f"; \
    done && \
    rm /tmp/bash_aliases_bmb

# Japanese input (BMB only; the base image is also used outside Japan):
# fcitx5 + Mozc with the GTK and Qt5 frontends (jammy has no Qt6 frontend).
# Windows start in English input; Ctrl+Space, or Ctrl+Shift pressed and
# released on their own (for macOS, where Ctrl+Space does not reach the
# container), switches to Japanese. The hotkeys are in build/fcitx5/config.
# fcitx5-config-qt is the settings window behind "Configure" in the panel
# menu (without it, only the folder ~/.config/fcitx5 opens). The same setup
# as docker-abis-2027 (noble), adapted to jammy.
# The session's LANG and *_IM_MODULE variables are in build/vnc/supervisord.conf.
RUN --mount=type=bind,source=build/apt/apt-mirror.sh,target=/tmp/apt-mirror.sh \
    set -ex && \
    sh /tmp/apt-mirror.sh on && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
      fcitx5 fcitx5-mozc fcitx5-frontend-gtk3 fcitx5-frontend-gtk4 \
      fcitx5-frontend-qt5 fcitx5-config-qt && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    sh /tmp/apt-mirror.sh off
# Without this Mozc does not work on Apple Silicon Macs (the reason is in the
# .c file); fcitx5.desktop preloads it into fcitx5.
COPY --from=shim-builder /mozc-exe-shim.so /usr/local/lib/mozc-exe-shim.so
COPY build/fcitx5/fcitx5.desktop /etc/xdg/autostart/fcitx5.desktop
COPY --chown=brain:brain build/fcitx5/profile build/fcitx5/config /home/brain/.config/fcitx5/
# Firefox: no "Translate this page?" for Japanese pages (the session's
# en_US.UTF-8 makes Firefox offer it on every one). A default pref, so the
# base image's policies.json stays as it is.
COPY build/firefox/bmb-japanese.js /usr/lib/firefox/defaults/pref/bmb-japanese.js

# Japanese (UTF-8) copy and paste through the noVNC clipboard (BMB only, like
# the Japanese input). Both ends have to support the Extended Clipboard:
# - server: TigerVNC's Xvnc replaces Xvfb + x11vnc (x11vnc is Latin-1 only)
# - client: noVNC >= 1.2; jammy has 1.0.0, so 1.3.0 (the version in
#   docker-abis-2027) comes from GitHub into /usr/local/share/novnc
# The base's Xvfb, x11vnc and noVNC stay installed but unused: removing them
# here would not shrink the image.
# build/vnc/supervisord.conf replaces the base's file as a whole. If sha256sum
# stops the build after a BASE_TAG change, merge what changed in the base's
# file into ours, then update BASE_SUPERVISORD_SHA256.
# XFCE keeps the wallpaper per monitor name, which is VNC-0 instead of Xvfb's
# "screen".
ARG NOVNC_VERSION=1.3.0
ARG NOVNC_SHA256=ee8f91514c9ce9f4054d132f5f97167ee87d9faa6630379267e569d789290336
ARG BASE_SUPERVISORD_SHA256=8cbe97a2cda7a6e0eb3cd3e563de928da53d0acc05e35867dafd3715d4a03284
RUN --mount=type=bind,source=build/apt/apt-mirror.sh,target=/tmp/apt-mirror.sh \
    --mount=type=bind,source=build/vnc/patch-novnc.py,target=/tmp/patch-novnc.py \
    set -ex && \
    echo "$BASE_SUPERVISORD_SHA256  /etc/supervisor/conf.d/supervisord.conf" | sha256sum -c - && \
    sh /tmp/apt-mirror.sh on && \
    apt-get update && \
    apt-get install -y --no-install-recommends tigervnc-standalone-server && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    sh /tmp/apt-mirror.sh off && \
    test -x /usr/bin/Xtigervnc && \
    wget -qO /tmp/novnc.tar.gz "https://github.com/novnc/noVNC/archive/refs/tags/v${NOVNC_VERSION}.tar.gz" && \
    echo "$NOVNC_SHA256  /tmp/novnc.tar.gz" | sha256sum -c - && \
    mkdir -p /usr/local/share/novnc && \
    tar xzf /tmp/novnc.tar.gz -C /usr/local/share/novnc --strip-components=1 --no-same-owner && \
    rm /tmp/novnc.tar.gz && \
    cd /usr/local/share/novnc && \
    rm -rf docs tests snap utils po karma.conf.js && \
    python3 /tmp/patch-novnc.py /usr/local/share/novnc && \
    desktop=/home/brain/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml && \
    grep -q '"monitorscreen"' "$desktop" && \
    sed -i 's|"monitorscreen"|"monitorVNC-0"|' "$desktop" && \
    chown brain:brain "$desktop"
COPY --chmod=755 build/vnc/start-xvnc.sh /usr/local/bin/start-xvnc.sh
COPY build/vnc/supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# tmux, for the launcher's 2_Use_Terminal: closing its window leaves the shell
# and its jobs running, and opening it again returns to the same screen.
RUN --mount=type=bind,source=build/apt/apt-mirror.sh,target=/tmp/apt-mirror.sh \
    set -ex && \
    sh /tmp/apt-mirror.sh on && \
    apt-get update && \
    apt-get install -y --no-install-recommends tmux && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    sh /tmp/apt-mirror.sh off
COPY build/tmux/tmux.conf /etc/tmux.conf

# The base image's CMD (startup.sh as root, then brain) is inherited.
