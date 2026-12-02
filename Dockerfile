# syntax=docker/dockerfile:1
FROM debian:bookworm-slim AS builder
ARG DEVAULT_REPO_URL=https://github.com/arqop/devault-legacy.git
ARG DEVAULT_REF=v1.2.1
ARG DEVAULT_COMMIT=c41fda5fbd141871eec81ced1db8ea7ee3bcd2d5
ARG MAKE_JOBS=4
ENV DEBIAN_FRONTEND=noninteractive
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates git cmake ninja-build pkg-config binutils build-essential bsdextrautils python3 \
      libsodium-dev libgmp-dev libevent-dev libboost-filesystem-dev libboost-system-dev \
      libboost-program-options-dev libboost-thread-dev libboost-chrono-dev libboost-random-dev \
      libboost-test-dev libzmq3-dev libdb5.3-dev libdb5.3++-dev \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /tmp
RUN git clone --depth 1 --branch "${DEVAULT_REF}" --single-branch "${DEVAULT_REPO_URL}" devault-src \
    && actual_commit="$(git -C /tmp/devault-src rev-parse HEAD)" \
    && echo "Resolved ${DEVAULT_REF} to ${actual_commit}" \
    && test "${actual_commit}" = "${DEVAULT_COMMIT}" \
    && sed -i '1i #include <cstdint>' /tmp/devault-src/src/tinyformat.h \
    && sed -i '1i #include <cstdint>' /tmp/devault-src/src/core_io.h \
    && sed -i '1i #include <cstdint>' /tmp/devault-src/src/primitives/create_bls_transaction.h \
    && sed -i '1i #include <optional>' /tmp/devault-src/src/bls/bls_functions.h \
    && sed -i '1i #include <mutex>' /tmp/devault-src/src/rwcollection.h \
    && sed -i 's/^    int64_t toInt() const { return amount; }$/    constexpr int64_t toInt() const { return amount; }/' /tmp/devault-src/src/amount.h \
    && perl -0pi -e 's/find_package\(Miniupnpc REQUIRED\)/if(ENABLE_UPNP)\nfind_package(Miniupnpc REQUIRED)\nendif()/g' /tmp/devault-src/src/CMakeLists.txt \
    && sed -i '1i #include <stdexcept>' /tmp/devault-src/src/support/lockedpool.cpp
WORKDIR /tmp/devault-src
RUN mkdir -p build && cd build \
    && cmake -G Ninja .. \
      -DCMAKE_BUILD_TYPE=Release -DBUILD_QT=OFF -DBUILD_BENCH=OFF -DBUILD_CTESTS=OFF \
      -DBUILD_SEEDER=OFF -DBUILD_WALLET=ON -DBUILD_ZMQ=ON -DENABLE_UPNP=OFF \
      -DENABLE_QRCODE=OFF -DENABLE_HARDENING=ON \
    && ninja -j"${MAKE_JOBS}" \
    && strip --strip-unneeded ./devaultd ./devault-cli ./devault-tx \
    && install -Dm755 ./devaultd /out/devaultd \
    && install -Dm755 ./devault-cli /out/devault-cli \
    && install -Dm755 ./devault-tx /out/devault-tx \
    && install -Dm644 ../COPYING /out/upstream-COPYING

FROM debian:bookworm-slim
ARG DEVAULT_VERSION=1.2.1
ARG DEVAULT_COMMIT=c41fda5fbd141871eec81ced1db8ea7ee3bcd2d5
LABEL org.opencontainers.image.title="DeVault Core" \
      org.opencontainers.image.description="DeVault Core built from pinned upstream source" \
      org.opencontainers.image.source="https://github.com/arqop/docker-devault" \
      org.opencontainers.image.documentation="https://github.com/arqop/docker-devault" \
      org.opencontainers.image.revision="${DEVAULT_COMMIT}" \
      org.opencontainers.image.version="${DEVAULT_VERSION}"
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates libsodium23 libgmp10 libevent-2.1-7 libevent-pthreads-2.1-7 \
      libboost-filesystem1.74.0 libboost-chrono1.74.0 libboost-program-options1.74.0 \
      libboost-random1.74.0 libboost-system1.74.0 libboost-thread1.74.0 \
      libzmq5 libdb5.3 libdb5.3++ \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 devault \
    && useradd --system --uid 10001 --gid 10001 --create-home --home-dir /home/devault --shell /usr/sbin/nologin devault \
    && install -d -o 10001 -g 10001 /home/devault/.devault /usr/share/doc/devault
COPY --from=builder /out/devaultd /usr/local/bin/devaultd
COPY --from=builder /out/devault-cli /usr/local/bin/devault-cli
COPY --from=builder /out/devault-tx /usr/local/bin/devault-tx
COPY --from=builder /out/upstream-COPYING /usr/share/doc/devault/upstream-COPYING
RUN devaultd -version && devault-cli -version
ENV HOME=/home/devault
WORKDIR /home/devault
USER 10001:10001
VOLUME ["/home/devault/.devault"]
EXPOSE 33039
HEALTHCHECK --interval=30s --timeout=10s --start-period=2m --retries=5 CMD devault-cli -datadir=/home/devault/.devault -conf=/home/devault/.devault/devault.conf getblockchaininfo >/dev/null || exit 1
ENTRYPOINT ["devaultd"]
CMD ["-datadir=/home/devault/.devault", "-conf=/home/devault/.devault/devault.conf", "-daemon=0", "-printtoconsole", "-bypasspassword"]
