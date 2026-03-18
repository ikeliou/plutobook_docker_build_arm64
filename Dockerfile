# ---- Stage 1: Builder ----
FROM debian:bookworm AS builder

# 1. 安裝基礎工具與 ARM64 交叉編譯工具鏈
RUN apt-get update && apt-get install -y \
    build-essential \
    python3 \
    wget \
    gcc-aarch64-linux-gnu \
    g++-aarch64-linux-gnu \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

# 2. 下載並解壓 ICU 74.2 原始碼
RUN wget https://github.com/unicode-org/icu/releases/download/release-74-2/icu4c-74_2-src.tgz \
    && tar -xf icu4c-74_2-src.tgz \
    && rm icu4c-74_2-src.tgz

# 3. 編譯 Host (x86_64) 工具 — cross-compile 時需要
RUN cd /build/icu/source \
    && mkdir -p build-host && cd build-host \
    && ../configure --disable-samples --disable-tests \
    && make -j$(nproc)

# 4. 交叉編譯 ARM64 目標，並安裝至 /build/export
RUN cd /build/icu/source \
    && mkdir -p build-target && cd build-target \
    && CC=aarch64-linux-gnu-gcc \
       CXX=aarch64-linux-gnu-g++ \
       ../configure \
         --host=aarch64-linux-gnu \
         --with-cross-build=/build/icu/source/build-host \
         --prefix=/opt/icu74-arm64 \
         --disable-samples \
         --disable-tests \
    && make -j$(nproc) \
    && make install DESTDIR=/build/export

RUN apt update; apt install -y git
RUN git clone https://github.com/plutoprint/plutobook.git --branch v0.15.0 /plutobook
RUN apt install -y meson ninja-build pkg-config python3-pip
RUN pip3 install --upgrade meson --break-system-packages
RUN dpkg --add-architecture arm64
RUN apt update
#RUN apt install -y libexpat1-dev:arm64 libfreetype6-dev:arm64 libfontconfig1-dev:arm64 libharfbuzz-dev:arm64 libcairo2-dev:arm64 libturbojpeg0-dev:arm64 libwebp-dev:arm64
RUN apt install -y libturbojpeg0-dev:arm64
WORKDIR /plutobook
COPY arm64_cross.txt ./
ENV PKG_CONFIG_PATH=/build/export/opt/icu74-arm64/lib/pkgconfig:/usr/lib/aarch64-linux-gnu/pkgconfig
ENV PKG_CONFIG_SYSROOT_DIR=/build/export
RUN meson setup build --cross-file arm64_cross.txt \
    -Dcpp_args="-I/build/export/opt/icu74-arm64/include" \
    -Dc_args="-I/build/export/opt/icu74-arm64/include" \
    -Dcpp_link_args="-L/build/export/opt/icu74-arm64/lib -Wl,-rpath,/opt/icu74-arm64/lib -lturbojpeg -lm" \
    -Dc_link_args="-L/build/export/opt/icu74-arm64/lib -Wl,-rpath,/opt/icu74-arm64/lib -lturbojpeg -lm"
RUN meson compile -C build

# ---- Stage 2: 僅保留編譯產物 ----
FROM scratch
COPY --from=builder /build/export/opt/icu74-arm64 /icu74-arm64
COPY --from=builder /plutobook/build /plutobook-build
CMD ["aarch64-linux-gnu-readelf", "-d", "build/libplutobook.so.0.15.0", "|", "grep", "NEEDED"]
