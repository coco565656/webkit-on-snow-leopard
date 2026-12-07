#!/bin/sh
# Run inside a staged WKBrowser bundle after extracting the Tiger WebKit frameworks.
set -eu
cd "$1/Contents"
j=JavaScriptCore.framework/Versions/A/JavaScriptCore
w=WebKit.framework/Versions/A/WebKit
c=WebKit.framework/Versions/A/Frameworks/WebCore.framework/Versions/A/WebCore
base=/System/Library/Frameworks
localbase=@executable_path/../Frameworks
# Short relative names fit the existing Mach-O load command space on Tiger.
ln -sf "$j" Frameworks/JSC
ln -sf "$w" Frameworks/WK
ln -sf "$c" Frameworks/WC
for pair in "JSC $j" "WK $w" "WC $c"; do
    set -- $pair
    chmod u+w "Frameworks/$2"
    install_name_tool -id "$localbase/$1" "Frameworks/$2"
done
for f in MacOS/WKBrowserShellTest "Frameworks/$w" "Frameworks/$c"; do
    for pair in "JSC $j" "WK $w" "WC $c"; do
        set -- $pair
        if otool -L "$f" | grep -F "$base/$2 (" >/dev/null; then
            install_name_tool -change "$base/$2" "$localbase/$1" "$f"
        fi
    done
done
