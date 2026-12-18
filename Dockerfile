# syntax=docker/dockerfile:1
#
# docker-p4d – Docker image for linux-p4d (https://github.com/horchi/linux-p4d)
#
# Build:  docker build --build-arg P4D_VERSION=0.11.10 -t docker-p4d .
#

ARG DEBIAN_RELEASE=trixie

# ---------------------------------------------------------------------------
# Build stage: compile p4d, p4 and w1mqtt from the upstream sources
# ---------------------------------------------------------------------------
FROM debian:${DEBIAN_RELEASE}-slim AS build

ARG P4D_VERSION=0.11.10
ARG P4D_REPO=https://github.com/horchi/linux-p4d.git

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      build-essential pkg-config git ca-certificates \
      libssl-dev libjansson-dev libcurl4-openssl-dev libmariadb-dev \
      uuid-dev libcap-dev liblua5.3-dev libsystemd-dev zlib1g-dev \
      libwebsockets-dev \
 && rm -rf /var/lib/apt/lists/*

# The upstream Makefile asks pkg-config for 'libwebsockets_static'. Debian only
# ships 'libwebsockets.pc', so provide an alias that points to the distro lib
# (p4d is then linked dynamically against libwebsockets).
RUN pcdir="$(dirname "$(find /usr/lib -name libwebsockets.pc | head -n1)")" \
 && sed 's/^Name:.*/Name: libwebsockets_static/' "$pcdir/libwebsockets.pc" \
      > "$pcdir/libwebsockets_static.pc"

RUN git clone --depth 1 --branch "${P4D_VERSION}" "${P4D_REPO}" /src
WORKDIR /src

RUN make -j"$(nproc)" all \
 && make install DESTDIR=/out PREFIX=/usr \
 && rm -rf /out/DEBIAN /out/fwpn /out/etc/systemd

# Web UI keep-alive: upstream reconnects the WebSocket if no message arrives
# within 4 s. While p4d polls the S3200 over the serial line it sends no pings,
# so the browser reconnects and redraws the page (login inputs get cleared).
# Raise the timeout; fail the build if upstream changes the code.
ARG WEB_PING_TIMEOUT_MS=30000
RUN f=/out/var/lib/p4d/main.js \
 && n="$(grep -c 'pingTimeoutMs = 4000;' "$f")" \
 && [ "$n" -ge 1 ] || { echo "ERROR: 'pingTimeoutMs = 4000;' not found in $f – check the patch" >&2; exit 1; } \
 && sed -i "s/pingTimeoutMs = 4000;/pingTimeoutMs = ${WEB_PING_TIMEOUT_MS};/g" "$f" \
 && echo "patched $n occurrence(s) of pingTimeoutMs in $f"

# Hide the setup menus 'Wifi' (nmcli/NetworkManager) and 'System Services'
# (systemd via D-Bus). Both control the host and cannot work in a container.
RUN f=/out/var/lib/p4d/main.js \
 && for m in "addSetupMenuButton('Wifi', 'system', 'wifis');" \
             "addSetupMenuButton('System Services', 'system', 'system-services');"; do \
      grep -qF "$m" "$f" || { echo "ERROR: '$m' not found in $f – check the patch" >&2; exit 1; }; \
      sed -i "s|^\( *\)$m|\1// hidden in docker-p4d: $m|" "$f"; \
      grep -qF "// hidden in docker-p4d: $m" "$f" || { echo "ERROR: hiding '$m' failed" >&2; exit 1; }; \
    done \
 && echo "hid Wifi and System Services menus in $f"

# ---------------------------------------------------------------------------
# Runtime stage
# ---------------------------------------------------------------------------
FROM debian:${DEBIAN_RELEASE}-slim

ARG P4D_VERSION=0.11.10

LABEL org.opencontainers.image.title="docker-p4d" \
      org.opencontainers.image.description="linux-p4d (Fröling S3200 data logger) as Docker image" \
      org.opencontainers.image.source="https://github.com/N3m3515/docker-p4d" \
      org.opencontainers.image.licenses="GPL-2.0" \
      org.opencontainers.image.version="${P4D_VERSION}"

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      tini ca-certificates tzdata tzdata-legacy locales coreutils \
      libjansson4 libcurl4t64 libmariadb3 libuuid1 libcap2 liblua5.3-0 \
      libsystemd0 zlib1g libssl3t64 libwebsockets19t64 \
      mosquitto mosquitto-clients \
      msmtp msmtp-mta bsd-mailx \
      mariadb-client python3 jq jo bc curl \
 && sed -i '/de_DE.UTF-8/s/^# //' /etc/locale.gen && locale-gen \
 && test -e /usr/share/zoneinfo/CET \
 && rm -rf /var/lib/apt/lists/*

ENV LANG=de_DE.UTF-8 \
    LANGUAGE=de_DE.UTF-8 \
    LC_ALL=de_DE.UTF-8

COPY --from=build /out/ /
COPY images/*.jpg /var/lib/p4d/img/backgrounds/
COPY rootfs/ /

RUN chmod 755 /usr/local/bin/docker-entrypoint.sh \
 && mkdir -p /etc/p4d/scripts.d/user /var/lib/p4d/img/user /var/lib/mosquitto \
 && chown mosquitto:mosquitto /var/lib/mosquitto

# Web interface and MQTT broker
EXPOSE 1111 1883

# Check that the p4d process is running. Independent of the web port (configurable
# in the web UI) and without touching the serial line, which p4d itself owns.
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
  CMD grep -qsx p4d /proc/[0-9]*/comm || exit 1

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/docker-entrypoint.sh"]
