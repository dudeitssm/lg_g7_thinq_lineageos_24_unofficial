#!/bin/sh
# Container entrypoint for the g710ulm LOS 24 build image.
#
# No args    -> interactive bash in the source tree (/src)
# With args  -> run them from /src, e.g.:
#   ... g7los24-build sh -c '. build/envsetup.sh && lunch lineage_g710ulm-cp2a-userdebug && m bacon'
set -e
cd /src 2>/dev/null || cd /srv
if [ $# -eq 0 ]; then
    exec bash
fi
exec "$@"
