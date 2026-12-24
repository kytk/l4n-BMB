"""Apply the base image's two noVNC fixes to the noVNC given as argument.

Same edits as in l4n-HCPpipelines' Dockerfile (its LOG.md, 2026-09-28); the
third one, websockify's Cache-Control, is already in the base's websockify.
Each pattern must occur exactly once, or the build stops.
"""
import sys

UI = sys.argv[1] + "/app/ui.js"
EDITS = [
    # Scale the remote screen to the browser window instead of scrollbars.
    ("UI.initSetting('resize', 'off');",
     "UI.initSetting('resize', 'local');"),
    # An "encrypt" left in localStorage by another noVNC on the same port
    # would make this one try wss:// and hang; force the value on every load.
    ("UI.initSetting('encrypt', (window.location.protocol === \"https:\"));",
     "UI.updateSetting('encrypt', (window.location.protocol === \"https:\"));"),
]

s = open(UI, encoding="utf-8").read()
for old, new in EDITS:
    if s.count(old) != 1:
        sys.exit("patch target appears %d times in %s: %r" % (s.count(old), UI, old))
    s = s.replace(old, new)
open(UI, "w", encoding="utf-8").write(s)
