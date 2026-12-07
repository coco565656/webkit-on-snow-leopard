#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work="$PWD/tls-modern"
mkdir -p "$work"
root=${WK610_ROOT:-$HOME/wk610}
toolchain="$HOME/Library/Developer/Toolchains/WK610.xctoolchain/usr/bin"
sdk="$root/sdk-overlay.sdk"
export CC="$toolchain/clang"
export CFLAGS="-target x86_64-apple-macos10.6 -isysroot $sdk -O2"
export LDFLAGS="-target x86_64-apple-macos10.6 -isysroot $sdk"

cd "$work"
for dependency in libressl-4.4.1 curl-8.23.0 zlib-1.4; do
    if [ "$dependency" = libressl-4.4.1 ]; then
        base=https://cdn.openbsd.org/pub/OpenBSD/LibreSSL
        sha=290cdf1b53c086255dc302f118b98602a444e9ae6d11e9bfdd8c9b1b60aa3a22
    elif [ "$dependency" = curl-8.23.0 ]; then
        base=https://curl.se/download
        sha=e3de77cfa6367083c776a26647fc9f633b538c06c3baa73d931a252ac8f72b49
    else
        base=https://zlib.net
        sha=02dd159783677a749c04adbdd02b55b8a2bcc7e054f51b76b549199a916ad584
    fi
    archive="$dependency.tar.gz"
    if [ ! -f "$archive" ]; then
        /usr/bin/curl --fail --silent --show-error --max-time 60 --output "$archive.part" "$base/$archive"
        mv "$archive.part" "$archive"
    fi
    printf '%s  %s\n' "$sha" "$archive" | shasum -a 256 -c -
    [ -d "$dependency" ] || tar xf "$archive"
done

if [ ! -f "$work/out/lib/libssl.a" ] || [ ! -f "$work/out/lib/libcrypto.a" ]; then
    cd "$work/libressl-4.4.1"
    ./configure --disable-shared --enable-static --disable-tests --prefix="$work/out" \
      > "$work/libressl-config.log" 2>&1
    nice -n 8 make -j4 > "$work/libressl-build.log" 2>&1
    make install > "$work/libressl-install.log" 2>&1
fi
if [ ! -f "$work/zlib-1.4/libz.a" ]; then
    cd "$work/zlib-1.4"
    ./configure --static --solo > "$work/zlib-build.log" 2>&1
    make -j4 libz.a >> "$work/zlib-build.log" 2>&1
fi
cd "$work/.."
[ -s "$work/libcurl-8.23.0-sl.a" ] || ./build-modern-curl.sh
WK610_CURL_ROOT="$work/curl-sdk/curl-8.23.0" WK610_TLS_ROOT="$work/out" \
    WK610_CURL_ARCHIVE="$work/libcurl-8.23.0-sl.a" WK610_ZLIB_ARCHIVE="$work/zlib-1.4/libz.a" ./build.sh
