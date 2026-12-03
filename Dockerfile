FROM alpine:3.19 AS builder

ARG MKGMAP_VERSION=r4924
ARG GMT_URL=http://www.gmaptool.eu/sites/default/files/lgmt08220.zip
ARG GMT_SHA256=
ARG MKGMAP_SHA256=

RUN apk add --no-cache wget unzip ca-certificates

WORKDIR /build

RUN set -eux; \
    wget -q -O /tmp/lgmt.zip "$GMT_URL"; \
    if [ -n "$GMT_SHA256" ]; then \
        printf '%s  %s\n' "$GMT_SHA256" /tmp/lgmt.zip > /tmp/lgmt.zip.sha256; \
        sha256sum -c /tmp/lgmt.zip.sha256; \
    else \
        echo "WARNING: GMT_SHA256 not set, skipping checksum verification"; \
    fi; \
    unzip -q /tmp/lgmt.zip gmt -d /tmp/gmt; \
    mkdir -p /out; \
    cp /tmp/gmt/gmt /out/gmt; \
    chmod 0755 /out/gmt

RUN set -eux; \
    wget -q -O /tmp/mkgmap.zip "https://www.mkgmap.org.uk/download/mkgmap-${MKGMAP_VERSION}.zip"; \
    if [ -n "$MKGMAP_SHA256" ]; then \
        printf '%s  %s\n' "$MKGMAP_SHA256" /tmp/mkgmap.zip > /tmp/mkgmap.zip.sha256; \
        sha256sum -c /tmp/mkgmap.zip.sha256; \
    else \
        echo "WARNING: MKGMAP_SHA256 not set, skipping checksum verification"; \
    fi; \
    unzip -q /tmp/mkgmap.zip -d /tmp/mkgmap; \
    mkdir -p /out/mkgmap; \
    cp -a "/tmp/mkgmap/mkgmap-${MKGMAP_VERSION}/." /out/mkgmap/


FROM alpine:3.19

LABEL org.opencontainers.image.title="openmtbmap/openvelomap Garmin image builder" \
      org.opencontainers.image.description="Build Garmin gmapsupp.img files from openmtbmap.org and openvelomap.org downloads" \
      org.opencontainers.image.authors="Bernhard Tittelbach <xro@realraum.at>, Fabian Hausmann" \
      org.opencontainers.image.url="https://github.com/fhausmann/openmtbmap_openvelomap_linux" \
      org.opencontainers.image.source="https://github.com/fhausmann/openmtbmap_openvelomap_linux" \
      org.opencontainers.image.licenses="CC-BY-SA-3.0"

RUN apk add --no-cache bash p7zip openjdk17-jre-headless

COPY --from=builder /out/gmt /usr/local/bin/gmt
COPY --from=builder /out/mkgmap /usr/local/share/mkgmap
COPY create_omtb_garmin_img.sh /usr/local/bin/create_omtb_garmin_img.sh

RUN chmod +x /usr/local/bin/gmt /usr/local/bin/create_omtb_garmin_img.sh

COPY LICENSE README.md /usr/local/share/doc/openmtbmap_openvelomap_linux/

ENTRYPOINT ["/usr/local/bin/create_omtb_garmin_img.sh", "-m", "/usr/local/share/mkgmap/mkgmap.jar"]
