#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source_root=${WK610_ROOT:-$HOME/wk610}
sdk="$source_root/sdk-overlay.sdk"
clang="$HOME/Library/Developer/Toolchains/WK610.xctoolchain/usr/bin/clang"
dist="$source_root/dist"
tls=${WK610_TLS_ROOT:-$source_root/stage4-spike/out}
curl_root=${WK610_CURL_ROOT:-$source_root/stage4-spike/curl-rebuild.oijpQF/curl-7.88.1}
ca_bundle=${WK610_CA_BUNDLE:-/usr/local/etc/ca-certificates/cert.pem}
curl_archive=${WK610_CURL_ARCHIVE:-$curl_root/lib/.libs/libcurl.a}
test_flags=()
zlib_flags=(-lz)
if [ -n "${WK610_ZLIB_ARCHIVE:-}" ]; then
  zlib_flags=("$WK610_ZLIB_ARCHIVE")
fi
bundle_id=org.wk610.browser.preview
if [ "${WK610_TEST_BUILD:-0}" = 1 ]; then
  test_flags+=(-DWK_BROWSER_TEST=1)
  bundle_id=org.wk610.browser.checks
fi

test -x "$clang"
test -s "$ca_bundle"
test -f "$curl_archive"
work=$(mktemp -d "$PWD/build.XXXXXXXX")
app="$work/WKBrowser.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
bash wat-editor/package.sh "$app/Contents/Resources"
cp -R Safari505Chrome "$app/Contents/Resources/"
cp "$dist/WKBrowser.app/Contents/Info.plist" "$app/Contents/"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $bundle_id" \
  -c 'Add :LSMinimumSystemVersion string 10.6.8' \
  -c 'Add :CFBundleShortVersionString string 0.2' -c 'Add :CFBundleVersion string 2' \
  "$app/Contents/Info.plist"
cp "$dist/test.html" "$app/Contents/Resources/"
cp -L "$ca_bundle" "$app/Contents/Resources/cacert.pem"
licenses="$app/Contents/Resources/Licenses"
mkdir -p "$licenses"
cp "$source_root/src/Source/WebKitLegacy/LICENSE" "$licenses/WebKitLegacy.txt"
cp "$source_root/src/Source/WebCore"/LICENSE-* "$licenses/"
cp "$source_root/src/Source/JavaScriptCore/COPYING.LIB" "$licenses/JavaScriptCore.txt"
cp "$source_root/icu/LICENSE" "$licenses/ICU.txt"
for library in libcxx libcxxabi libunwind; do
  cp "$source_root/llvm12/$library/LICENSE.TXT" "$licenses/$library.txt"
done
cp "$curl_root/COPYING" "$licenses/curl.txt"
if [ -n "${WK610_ZLIB_ARCHIVE:-}" ]; then
  cp "$(dirname "$WK610_ZLIB_ARCHIVE")/LICENSE" "$licenses/zlib.txt"
fi
if [ "$tls" = "$source_root/stage4-spike/out" ]; then
  cp "$source_root/stage4-spike/src/libressl-3.5.4/COPYING" "$licenses/LibreSSL.txt"
else
  cp "$tls/../libressl-4.4.1/COPYING" "$licenses/LibreSSL.txt"
fi
ditto "$dist/Frameworks" "$app/Contents/Frameworks"
cp -p "$dist"/lib/*.dylib "$app/Contents/Frameworks/"
cp -p "${WK610_WEBCORE:-$source_root/build/Release/WebCore.framework/WebCore}"   "$app/Contents/Frameworks/WebCore.framework/WebCore"
"$clang" -target x86_64-apple-macos10.6 -isysroot "$sdk" -O2 -Wall -Wextra \
  -Wno-unused-parameter -Wno-deprecated-declarations -Wl,-headerpad_max_install_names -Wl,-rpath,@executable_path/../Frameworks \
  -F "$dist/Frameworks" -I "$curl_root/include" ${test_flags[@]+"${test_flags[@]}"} \
  WKBrowser.m BrowserLibrary.m HTTPSProtocol.m -o "$app/Contents/MacOS/WKBrowser" \
  "$curl_archive" "$tls/lib/libssl.a" "$tls/lib/libcrypto.a" \
  -framework WebKitLegacy -framework AppKit -framework Foundation -framework CoreServices \
  -framework SystemConfiguration -framework LDAP "${zlib_flags[@]}"
/usr/bin/python3 - "$app" <<'PY'
from pathlib import Path
import subprocess
import sys

app = Path(sys.argv[1])
frameworks = app / "Contents" / "Frameworks"
libraries = {}
for framework in frameworks.glob("*.framework"):
    executable = framework / framework.stem
    libraries["Frameworks/" + str(executable.relative_to(frameworks))] = executable
for library in frameworks.glob("*.dylib"):
    libraries["lib/" + library.name] = library
prefix = "/Users/koko/wk610/"
replacement = {prefix + name: "@rpath/" + str(path.relative_to(frameworks))
               for name, path in libraries.items()}
for old in (
    "/System/Library/Frameworks/WebKit.framework/Versions/A/Frameworks/WebCore.framework/WebCore",
    "/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/JavaScriptCore",
    "/usr/lib/libsqlite3.dylib", "/usr/lib/libc++.1.dylib", "/usr/lib/libc++abi.1.dylib",
    "/usr/lib/libunwind.1.dylib", "/usr/lib/libcompression.dylib",
    "/Users/cocoro/wk610/icu64/lib/libicucore.dylib",
):
    name = Path(old).name
    path = next(path for path in libraries.values() if path.name == name)
    replacement[old] = "@rpath/" + str(path.relative_to(frameworks))
for executable in [app / "Contents/MacOS/WKBrowser", *libraries.values()]:
    args = []
    if executable in libraries.values():
        ids = subprocess.check_output(["/usr/bin/otool", "-D", str(executable)], text=True).splitlines()
        if len(ids) >= 2 and ids[1] in replacement:
            args += ["-id", replacement[ids[1]]]
    for line in subprocess.check_output(["/usr/bin/otool", "-L", str(executable)], text=True).splitlines()[1:]:
        name = line.strip().split(" (compatibility", 1)[0]
        if name in replacement:
            args += ["-change", name, replacement[name]]
    if args:
        subprocess.run(["/usr/bin/install_name_tool", *args, str(executable)], check=True)
PY
printf '%s\n' "$app"
