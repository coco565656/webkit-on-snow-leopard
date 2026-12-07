#!/bin/bash
set -euo pipefail
resources=$(cd "$1" && pwd)
cd "$(dirname "$0")"
mkdir -p "$resources/Licenses"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [ -n "${WABT_TARBALL:-}" ]; then
    cp "$WABT_TARBALL" "$tmp/wabt.tgz"
else
    curl -fsSL --retry 2 https://registry.npmjs.org/wabt/-/wabt-1.0.6.tgz -o "$tmp/wabt.tgz"
fi
(cd "$tmp" && echo "a16201ae83b85b34f17fae939c39cbf77c2d2cd3f446e90e970ef096290d5ed7  wabt.tgz" | shasum -a 256 -c >&2 && tar xzf wabt.tgz package/index.js package/LICENSE)
{
    cat editor.js
    echo '(function () {'
    cat "$tmp/package/index.js"
    echo 'return WabtModule(); });'
} >"$resources/WKWatEditor.js"
cp "$tmp/package/LICENSE" "$resources/Licenses/wabt-js.txt"
