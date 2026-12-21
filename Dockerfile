FROM linuxserver/vscodium:1.143.17232-ls303

# Force a new apt layer for the Chromium security release. Keep the image launcher
# when the package reinstalls its own copy. Fail if the mirror is still behind.
ARG CHROMIUM_MIN=156.0.8078.159-1~deb13u1
RUN cp /usr/bin/chromium /tmp/codium-launcher \
 && apt-get update \
 && apt-get install -y --only-upgrade chromium chromium-common chromium-l10n \
 && rm -rf /var/lib/apt/lists/* \
 && dpkg --compare-versions "$(dpkg-query -W -f='${Version}' chromium)" ge "$CHROMIUM_MIN" \
 && mv /usr/bin/chromium /usr/bin/chromium-real \
 && mv /tmp/codium-launcher /usr/bin/chromium

# The Chromium that opens links runs on Xwayland instead of as a Wayland client. The Selkies 2.3.0
# compositor doesn't keep a Wayland client's popups on the screen (selkies-project/selkies#721): its
# context menu near an edge was cut off. An X11 Chromium places its own menus. VSCodium draws its own
# menus inside its window and stays on Wayland. The build fails if the base drops the line.
RUN grep -q -- '--ozone-platform=wayland' /usr/bin/chromium \
 && sed -i 's/--ozone-platform=wayland/--ozone-platform=x11/' /usr/bin/chromium \
 && ! grep -q -- '--ozone-platform=wayland' /usr/bin/chromium

# MAX_RES capped the Xvfb screen on older X11 bases. This base streams a
# Wayland desktop, which ignores it (a 4K window became 4800x2700); on small
# plans 15-small-plan-resolution locks the size instead. Kept for X11 fallback.
ENV MAX_RES=3840x2160

# The Selkies 2.3 base (ls302+) has no nginx: Selkies serves the desktop itself, asking for
# CUSTOM_USER / PASSWORD (basic auth) on everything but its own GET /api/health, the template's
# healthcheck path. It listens on loopback :3002 here, behind railway-proxy on Railway's port, which
# relays it untouched and keeps answering the old /healthcheck path that services deployed from
# this repo still probe after an update.
ENV CUSTOM_PORT=3002 SELKIES_ADDR=127.0.0.1
COPY root/ /
RUN chmod +x /custom-cont-init.d/15-small-plan-resolution /custom-services.d/drop-file-cache /custom-services.d/railway-proxy /usr/local/bin/drop-file-cache /usr/local/bin/railway-proxy
