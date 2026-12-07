from pathlib import Path
import shlex
import subprocess

work = Path(__file__).resolve().parent
root = work.parent.parent
jsc = root / "src/Source/JavaScriptCore"
jsc_binary = root / "build/Release/JavaScriptCore.framework/Versions/A/JavaScriptCore"
object_file = root / "build/obj/JavaScriptCore.build/Release/JavaScriptCore.build/Objects-normal/x86_64/UnifiedSource98.o"
symbol = next(line.split()[-1] for line in subprocess.check_output(
    ["nm", "-a", str(object_file)], text=True).splitlines()
    if line.endswith("DeferredWorkTimer29didResumeScriptExecutionOwnerEv"))
exports = root / "jsc-extra3.exp"
existing = exports.read_text()
if symbol not in existing.splitlines():
    exports.write_text(existing.rstrip() + "\n" + symbol + "\n")
link = next(line for line in (work / "static-blocks-finalizer-build.log").read_text().splitlines()
            if "/scoped-jsc-linker++ " in line and " -dynamiclib " in line and " -o " in line and line.endswith("/JavaScriptCore"))
with (work / "jsc-matched-engine-link.log").open("w") as log:
    subprocess.run(shlex.split(link), cwd=jsc, stdout=log, stderr=subprocess.STDOUT, check=True)
assert symbol in subprocess.check_output(["nm", "-gU", str(jsc_binary)], text=True)

webcore = root / "src/Source/WebCore"
lines = (work / "webcore-compatibility-build.log").read_text().splitlines()
marker = next(i for i, line in enumerate(lines) if line.startswith("Ld ") and "/WebCore.framework/WebCore " in line)
with (work / "webcore-matched-engine-link.log").open("w") as log:
    subprocess.run(shlex.split(lines[marker + 2]), cwd=webcore, stdout=log, stderr=subprocess.STDOUT, check=True)
