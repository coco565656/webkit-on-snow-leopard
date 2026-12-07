from pathlib import Path
import shlex
import subprocess

root = Path.home() / "wk610"
logs = root / "codex-completion"
log = logs / "webcore-software-gl-build-attempt4.log"
found = next(line for line in log.read_text().splitlines()
    if " -x objective-c++ " in line and " -c " in line and "MediaPlayerPrivateAVFoundationObjC.mm" in line)
args = shlex.split(found)
for flag in ("-o", "-MF", "-MT", "--serialize-diagnostics"):
    if flag in args:
        i = args.index(flag)
        del args[i:i + 2]
for flag in ("-MMD", "-MD"):
    if flag in args:
        args.remove(flag)
for i, arg in enumerate(args):
    if arg == "-include" and "SharedPrecompiledHeaders" in args[i + 1]:
        args[i + 1] = str(root / "src/Source/WebCore/WebCorePrefix.h")
    if arg == "-include-pch":
        args[i] = "-include"
        args[i + 1] = str(root / "src/Source/WebCore/WebCorePrefix.h")
index = args.index("-c")
args[index] = "-fsyntax-only"
args[index + 1] = str(root / "src/Source/WebCore/platform/graphics/MediaPlayerPrivateWK610QTKit.mm")
args += ["-DENABLE_WK610_QTKIT_MEDIA=1"]
subprocess.run(args, cwd=root / "src/Source/WebCore", check=True)
