#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
root="$PWD/tls-modern"
curl_src="$root/curl-sdk/curl-8.23.0"
find "$curl_src/lib" -name 'libcurl_la-*.o' -print0 |
    xargs -0 /usr/bin/libtool -static -o "$root/libcurl-8.23.0-sl.a" 2> archive-warnings.log
export WK610_CURL_ROOT="$curl_src" WK610_CURL_ARCHIVE="$root/libcurl-8.23.0-sl.a"
export WK610_TLS_ROOT="$root/out" WK610_ZLIB_ARCHIVE="$root/zlib-1.4/libz.a"
app=$(./build.sh 2>final-modern-build.log) || { tail -65 final-modern-build.log; exit 1; }
printf '%s\n' "$app" > final-modern-app.txt
if [ "${WK610_BUILD_UI_CHECKS:-1}" = 1 ]; then
    test_app=$(WK610_TEST_BUILD=1 ./build.sh 2>ui-build.log) || { tail -65 ui-build.log; exit 1; }
    printf '%s\n' "$test_app" > ui-app.txt
fi
cat final-modern-app.txt
