#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/tls-modern"
work="$PWD"
root=${WK610_ROOT:-$HOME/wk610}
tls="$work/out"
zlib="$work/zlib-1.4"
toolchain="$HOME/Library/Developer/Toolchains/WK610.xctoolchain/usr/bin"
sdk="$root/sdk-overlay.sdk"
export CC="$toolchain/clang"
export CFLAGS="-target x86_64-apple-macos10.6 -isysroot $sdk -O2"
export LDFLAGS="-target x86_64-apple-macos10.6 -isysroot $sdk"
export CPPFLAGS="-target x86_64-apple-macos10.6 -isysroot $sdk -I$tls/include"
source_dir="$work/curl-sdk/curl-8.23.0"
mkdir -p "$work/curl-sdk"
[ -d "$source_dir" ] || tar xf curl-8.23.0.tar.gz -C "$work/curl-sdk"
test -f "$tls/lib/libssl.a"
test -f "$zlib/libz.a"
cd "$source_dir"
if [ ! -f lib/Makefile ]; then
    ./configure --disable-shared --enable-static --disable-docs --disable-manual --with-openssl="$tls" \
      --without-libpsl --without-libidn2 --without-zstd --without-brotli \
      --without-nghttp2 --without-nghttp3 --without-ngtcp2 --without-libssh2 \
      --disable-ldap --disable-ldaps --disable-ftp --disable-file --disable-dict \
      --disable-gopher --disable-imap --disable-mqtt --disable-pop3 --disable-rtsp \
      --disable-smb --disable-smtp --disable-telnet --disable-tftp \
      > "$work/curl-sdk-config.log" 2>&1
fi
nice -n 8 make -C lib -j4 libcurl.la CPPFLAGS="-I$zlib $CPPFLAGS" \
  LIBCURL_PC_LIBS_PRIVATE="-lssl -lcrypto $zlib/libz.a" \
  > "$work/curl-sdk-build.log" 2>&1
# Xcode's cctools and this libtool release produce an empty default .a
# for the static-only build. Assemble the compiled curl target objects.
if [ -s lib/.libs/libcurl.a ] && /usr/bin/nm -gU lib/.libs/libcurl.a | grep -q ' T _curl_easy_perform$'; then
    cp lib/.libs/libcurl.a "$work/libcurl-8.23.0-sl.a"
else
    find lib -name 'libcurl_la-*.o' -print0 | xargs -0 /usr/bin/libtool -static -o "$work/libcurl-8.23.0-sl.a"
fi
