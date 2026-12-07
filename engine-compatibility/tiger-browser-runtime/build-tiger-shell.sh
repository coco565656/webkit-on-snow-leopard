#!/bin/sh
set -eu
cd "$(dirname "$0")"
root=$PWD
contents="$root/WKBrowser.app/Contents"
out="$contents/MacOS/WKBrowserShellTest"
engine="${TIGER_ENGINE_CONTENTS:-$root/modern-engine/Contents}"

# Also support rebuilding an existing bundle with its installed compiler.
if [ ! -d "$engine" ]; then
    engine="$contents"
fi
test -x "$engine/MacOS/TigerScriptCompiler"
test -r "$engine/Frameworks/TigerJavaScriptCore"
library="$contents/Resources/TigerScriptCompiler.js"
if [ -r "$root/TigerScriptCompiler.js" ]; then
    library="$root/TigerScriptCompiler.js"
fi
test -s "$library"

cd "$root/powerpc-toolchain/browser-shell"
gcc -fobjc-exceptions -std=gnu99 -Os -framework Cocoa -framework WebKit WKBrowser.m BrowserLibrary.m -o "$out.next"
install_name_tool -change /System/Library/Frameworks/WebKit.framework/Versions/A/WebKit @executable_path/../Frameworks/WK "$out.next"
mkdir -p "$contents/Frameworks" "$contents/Resources"
if [ "$engine" != "$contents" ]; then
    install -m 755 "$engine/Frameworks/TigerJavaScriptCore" "$contents/Frameworks/TigerJavaScriptCore.next"
    install -m 755 "$engine/MacOS/TigerScriptCompiler" "$contents/MacOS/TigerScriptCompiler.next"
    mv "$contents/Frameworks/TigerJavaScriptCore.next" "$contents/Frameworks/TigerJavaScriptCore"
    mv "$contents/MacOS/TigerScriptCompiler.next" "$contents/MacOS/TigerScriptCompiler"
fi
if [ "$library" != "$contents/Resources/TigerScriptCompiler.js" ]; then
    install -m 644 "$library" "$contents/Resources/TigerScriptCompiler.js.next"
    mv "$contents/Resources/TigerScriptCompiler.js.next" "$contents/Resources/TigerScriptCompiler.js"
fi
for asset in TigerRuntime.js TigerWatEditor.js wasm/TigerPlatform.js wasm/TigerWebAssembly.js; do
    install -m 644 "$root/$asset" "$contents/Resources/${asset##*/}"
done
install -m 755 "$root/wat2wasm" "$contents/MacOS/wat2wasm"
mkdir -p "$contents/Resources/Licenses"
cp "$root"/Licenses/*.txt "$contents/Resources/Licenses/"
mv "$out.next" "$out"
