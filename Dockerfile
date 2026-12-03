FROM alpine:3.19 AS builder

ARG MKGMAP_VERSION=r4924

RUN apk add --no-cache wget unzip

WORKDIR /build

RUN wget -q "http://www.gmaptool.eu/sites/default/files/lgmt08220.zip" && \
    unzip -q lgmt08220.zip gmt && \
    mkdir -p /out && \
    cp gmt /out/gmt && \
    chmod 0755 /out/gmt

RUN wget -q "https://www.mkgmap.org.uk/download/mkgmap-${MKGMAP_VERSION}.zip" && \
    unzip -q "mkgmap-${MKGMAP_VERSION}.zip" -d mkgmap && \
    mkdir -p /out/mkgmap && \
    cp -a "mkgmap/mkgmap-${MKGMAP_VERSION}/." /out/mkgmap/


FROM alpine:3.19

RUN apk add --no-cache bash p7zip openjdk17-jre-headless

COPY --from=builder /out/gmt /usr/local/bin/gmt
COPY --from=builder /out/mkgmap /usr/local/share/mkgmap
COPY create_omtb_garmin_img.sh /usr/local/bin/create_omtb_garmin_img.sh

RUN chmod +x /usr/local/bin/gmt /usr/local/bin/create_omtb_garmin_img.sh

ENTRYPOINT ["/usr/local/bin/create_omtb_garmin_img.sh", "-m", "/usr/local/share/mkgmap/mkgmap.jar"]
