# webkit-on-snow-leopard
Mac OS X 10.6.8（Intel）と 10.4（PowerPC）向けの WebKit ブラウザのソースです。

| 読みたい部分 | ファイル・ディレクトリ |
|---|---|
| Intel 版のブラウザ、UI、HTTPS | [WKBrowser.m](WKBrowser.m)、[WKBrowserChrome.h](WKBrowserChrome.h)、[HTTPSProtocol.m](HTTPSProtocol.m) |
| Intel 版の WebKit 移植差分 | [engine/webkit-610-snow-leopard.patch](engine/webkit-610-snow-leopard.patch)、[compat](compat) |
| WebKit の機能別バックポートと検証用コード | [backports](backports)、[engine-compatibility](engine-compatibility) |
| PowerBook G4 / Tiger 版のブラウザ | [powerpc-toolchain/browser-shell](powerpc-toolchain/browser-shell) |
| Tiger 版の動画、WebGL、WebAssembly 互換処理 | [tiger-browser-runtime](engine-compatibility/tiger-browser-runtime)、[WAT コンパイラ関連](powerpc-toolchain/wasm/wabt) |

Intel 版エンジンのベースは [WebKit の Safari-610.1.15.5](https://github.com/WebKit/WebKit/tree/31091ac4645ca9caefb54b5716999225913ff8c1) です。該当コミットのチェックアウトに対して `git apply --check /path/to/engine/webkit-610-snow-leopard.patch` で差分を確認できます。機能別パッチには、開発途中のものや統合差分と重なるものがあります。

[build.sh](build.sh) は既存の SDK、ツールチェーン、WebKit フレームワーク、TLS ライブラリ、UI 素材を使って Intel 版アプリを組み立てるスクリプトです。これらの外部入力は別途用意してください。このリポジトリはソース閲覧用のスナップショットです。
