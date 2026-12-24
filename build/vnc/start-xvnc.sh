#!/bin/bash
# Start TigerVNC's Xvnc as display :1, at the size given by RESOLUTION.
# Version: 1.0.0
#
# RESOLUTION is WIDTHxHEIGHTxDEPTH (docker run -e RESOLUTION=1600x900x24), as
# Xvfb took it; the base image's startup.sh has already checked the format.
# Xvnc wants the size and the depth as two options, and unlike Xvfb it does
# not start at depth 8, so that becomes 24.
#
# -localhost: only websockify, in this container, connects to port 5900.
# -AlwaysShared: several browser tabs may connect (x11vnc -shared).
# Xtigervnc, not Xvnc: the base image's tightvncserver provides an Xvnc too.

set -u

resolution=${RESOLUTION:-1920x1080x24}
geometry=${resolution%x*}
depth=${resolution##*x}

if [[ "$depth" == 8 ]]; then
    echo "start-xvnc: depth 8 is not supported by Xvnc; using 24" >&2
    depth=24
fi

exec /usr/bin/Xtigervnc :1 -geometry "$geometry" -depth "$depth" \
    -rfbport 5900 -localhost \
    -SecurityTypes VncAuth -rfbauth /home/brain/.vnc/passwd \
    -AlwaysShared -desktop l4n-bmb
