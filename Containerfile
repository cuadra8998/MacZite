# MacZite: the mac look, better gaming.
# Bazzite + macOS Tahoe Liquid KDE (system components)
#
# Starts from the official Bazzite image and bakes in everything the
# macos-tahoe-liquid-kde installer would normally write into /usr with sudo:
# its build/runtime packages and its compiled components (Liquid dock and
# widgets, global menu, acrylic glass KWin effect, Kvantum engine, rounded
# corners). The per-user part of the installer still runs on the desktop.
#
# Build:   podman build -t localhost/bazzite-tahoe:latest .
ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite:stable
FROM ${BASE_IMAGE}

# Pinned Tahoe version; keep in sync with the checkout used on the desktop.
ARG TAHOE_REPO=https://github.com/lestercorderomurillo/macos-tahoe-liquid-kde.git
ARG TAHOE_COMMIT=3875c00f5403916d7ea1b032335d119d72c42f10

COPY desktop-install.sh /usr/bin/maczite-desktop-install
COPY desktop/ /usr/share/maczite/
COPY desktop/maczite-rename-apps.desktop /etc/xdg/autostart/maczite-rename-apps.desktop
COPY build/ /tmp/tahoe-image-build/
COPY effects/ /tmp/tahoe-image-build/effects/
COPY apps/ /tmp/tahoe-image-build/apps/
RUN bash /tmp/tahoe-image-build/build.sh "${TAHOE_REPO}" "${TAHOE_COMMIT}"

# Sanity-check the result as a bootable bootc/ostree image.
RUN bootc container lint

LABEL org.opencontainers.image.title="MacZite" \
      org.opencontainers.image.description="The mac look, better gaming. Bazzite with macOS Tahoe Liquid KDE built in."
