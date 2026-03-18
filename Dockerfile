# 使用標準 x86_64 Debian 作為編譯環境
FROM debian:bookworm

# 1. 安裝基礎工具與 ARM64 交叉編譯工具鏈
RUN apt-get update && apt-get install -y \
    build-essential \
    python3 \
    wget \
    gcc-aarch64-linux-gnu \
    g++-aarch64-linux-gnu \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

# 2. 下載 ICU 74.2 原始碼
RUN wget https://github.com/unicode-org/icu/releases/download/release-74-2/icu4c-74_2-src.tgz \
    && tar -xf icu4c-74_2-src.tgz

# 建立編譯腳本
RUN echo '#!/bin/bash\n\
set -e\n\
cd /build/icu/source\n\
\n\
echo "--- Step 1: Build Host (x86_64) tools ---"\n\
mkdir -p build-host && cd build-host\n\
../configure --disable-samples --disable-tests\n\
make -j$(nproc)\n\
cd ..\n\
\n\
echo "--- Step 2: Cross-compile for Target (ARM64) ---"\n\
mkdir -p build-target && cd build-target\n\
export CC=aarch64-linux-gnu-gcc\n\
export CXX=aarch64-linux-gnu-g++\n\
../configure --host=aarch64-linux-gnu --with-cross-build=$(pwd)/../build-host --prefix=/opt/icu74-arm64 --disable-samples --disable-tests\n\
make -j$(nproc)\n\
make install DESTDIR=/build/export\n\
\n\
echo "--- Done! Files are in /build/export/opt/icu74-arm64 ---"' > /build/compile.sh && chmod +x /build/compile.sh

CMD ["/build/compile.sh"]

