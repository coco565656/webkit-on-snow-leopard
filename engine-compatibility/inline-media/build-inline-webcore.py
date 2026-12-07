from pathlib import Path
import shlex
import subprocess

root = Path.home() / "wk610"
support = root / "codex-completion"
base = support / "software-gl-link-check"
output = support / "inline-video"
source_root = root / "src/Source/WebCore"
prefix = source_root / "WebCorePrefix.h"
prior_log = (support / "webcore-software-gl-build-attempt4.log").read_text().splitlines()
logs = prior_log + (support / "webcore-software-gl-build.log").read_text().splitlines()

def compile_object(original, new_source, name):
    command = next(line for line in reversed(logs)
        if " -x " in line and " -c " in line and f"/{original} " in line)
    args = shlex.split(command)
    target = output / name
    if target.exists() and target.stat().st_mtime >= new_source.stat().st_mtime:
        return target
    for flag, replacement in (
        ("-o", target),
        ("-MF", target.with_suffix(".d")),
        ("--serialize-diagnostics", target.with_suffix(".dia")),
    ):
        if flag in args:
            args[args.index(flag) + 1] = str(replacement)
    for index, arg in enumerate(args):
        if arg == "-include" and "SharedPrecompiledHeaders" in args[index + 1]:
            args[index + 1] = str(prefix)
        elif arg == "-include-pch":
            args[index] = "-include"
            args[index + 1] = str(prefix)
    args[args.index("-c") + 1] = str(new_source)
    args += ["-DENABLE_WK610_QTKIT_MEDIA=1"]
    with target.with_suffix(".compile.log").open("w") as log:
        subprocess.run(args, cwd=source_root, stdout=log, stderr=subprocess.STDOUT, check=True)
    return target

derived = root / "build/Release/DerivedSources/WebCore"
objects = {
    "Settings.o": compile_object("Settings.cpp", derived / "Settings.cpp", "Settings.o"),
    "UnifiedSource248.o": compile_object("UnifiedSource248.cpp", derived / "unified-sources/UnifiedSource248.cpp", "UnifiedSource248.o"),
}
qtkit = compile_object("MediaPlayerPrivateAVFoundationObjC.mm",
    source_root / "platform/graphics/MediaPlayerPrivateWK610QTKit.mm", "MediaPlayerPrivateWK610QTKit-retained-frame.o")

link_idx = next(i for i, line in enumerate(prior_log) if line.startswith("Ld ") and "WebCore.framework/WebCore" in line)
args = shlex.split(prior_log[link_idx + 2])
index = args.index("-dynamiclib") + 1
args[index:index] = ["-compatibility_version", "1.0.0", "-current_version", "610.1.15"]
inputs = (base / "objects.LinkFileList").read_text().splitlines()
found = {Path(item).name for item in inputs}
assert objects.keys() <= found, found & objects.keys()
inputs = [str(objects.get(Path(item).name, item)) for item in inputs]
inputs.append(str(qtkit))
filelist = output / "inline.LinkFileList"
filelist.write_text("\n".join(inputs) + "\n")
args[args.index("-filelist") + 1] = str(filelist)
args[args.index("-o") + 1] = str(output / "WebCore")
if "-dependency_info" in args:
    args[args.index("-dependency_info") + 2] = str(output / "link-dependencies.dat")
index = next(i for i, arg in enumerate(args) if arg.endswith("/libANGLE.a")) + 1
args[index:index] = [str(base / "CString.o"), str(base / "StringCompatibility.o"), "-framework", "QTKit"]
with (output / "inline-webcore-link.log").open("w") as log:
    subprocess.run(args, cwd=source_root, stdout=log, stderr=subprocess.STDOUT, check=True)
