ARG PIHOLE_DOCKER_TAG=2026.11.0

FROM alpine:3.20 AS builder

RUN apk update && apk add --no-cache \
    git build-base cmake linux-headers curl \
    gcc abuild binutils musl-dev \
    vim xxd python3 perl bzip2 \
    gmp-dev nettle-dev libidn2-dev libunistring-dev \
    libedit-dev sqlite-dev openssl-dev readline-dev zlib-dev \
    nettle-static libidn2-static libunistring-static libedit-static \
    sqlite-static openssl-libs-static readline-static zlib-static

RUN ls -l /usr/bin/xxd

# mbedtls 4.0.0 desde fuente (FTL v6.9 no compila con mbedtls 3.x de Alpine 3.20)
COPY mbedtls-4.0.0.tar.bz2 /tmp/mbedtls-4.0.0.tar.bz2
RUN cd /tmp && tar -xjf mbedtls-4.0.0.tar.bz2 && cd mbedtls-4.0.0 && \
    sed -i '/#define MBEDTLS_THREADING_C/s*^//**g' tf-psa-crypto/include/psa/crypto_config.h && \
    sed -i '/#define MBEDTLS_THREADING_PTHREAD/s*^//**g' tf-psa-crypto/include/psa/crypto_config.h && \
    cmake -S . -B build \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/usr/local \
      -DCMAKE_C_FLAGS="-fomit-frame-pointer -Wl,-z,max-page-size=32768" \
      -DENABLE_TESTING=OFF -DENABLE_PROGRAMS=OFF && \
    cmake --build build -j$(nproc) && \
    cmake --install build && \
    rm -rf /tmp/mbedtls-4.0.0*

COPY FTL /FTL
WORKDIR /FTL
ENV LDFLAGS="-static -Wl,-z,max-page-size=32768"
ENV CFLAGS="-O3"
RUN mkdir -p build && cd build && \
    cmake -DCMAKE_C_FLAGS="$CFLAGS" \
          -DCMAKE_EXE_LINKER_FLAGS="$LDFLAGS" \
          -DCMAKE_PREFIX_PATH=/usr/local \
          -DSTATIC=ON .. && \
    make -j$(nproc)

FROM pihole/pihole:${PIHOLE_DOCKER_TAG} AS official_assets

FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    sqlite3 \
    procps \
    net-tools \
    iproute2 \
    cron \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd -g 999 pihole && \
    useradd -r -u 999 -g pihole pihole

COPY --from=builder /FTL/build/pihole-FTL /usr/bin/pihole-FTL

COPY --from=official_assets /var/www/html /var/www/html
COPY --from=official_assets /opt/pihole /opt/pihole
COPY --from=official_assets /usr/local/bin/pihole /usr/local/bin/pihole
COPY --from=official_assets /etc/.pihole /etc/.pihole

RUN mkdir -p /etc/pihole /run/pihole /var/log/pihole /etc/dnsmasq.d && \
    chown -R pihole:pihole /etc/pihole /run/pihole /var/log/pihole \
                           /var/www/html /opt/pihole /etc/.pihole /etc/dnsmasq.d && \
    chmod +x /usr/bin/pihole-FTL /usr/local/bin/pihole

EXPOSE 53/tcp 53/udp 80/tcp 443/tcp

HEALTHCHECK CMD /usr/bin/pihole-FTL -t || exit 1

ENTRYPOINT ["/usr/bin/pihole-FTL"]
CMD ["no-daemon"]
