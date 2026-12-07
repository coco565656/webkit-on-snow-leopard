from pathlib import Path
import shlex
import subprocess

work = Path(__file__).resolve().parent
root = work.parent.parent
source = root / "src/Source/WebCore"
logs = (work / "webcore-compatibility-build.log").read_text().splitlines()
output = work / "texture-matched"
output.mkdir(exist_ok=True)
objects = {}

for unit in (166, 169, 262):
    name = f"UnifiedSource{unit}"
    command = next(line for line in reversed(logs)
                   if " -x " in line and " -c " in line and f"/{name}.cpp " in line)
    args = shlex.split(command)
    output_object = output / (name + ".o")
    for flag, filepath in (("-o", output_object), ("-MF", output_object.with_suffix(".d")),
                           ("--serialize-diagnostics", output_object.with_suffix(".dia"))):
        if flag in args:
            args[args.index(flag) + 1] = str(filepath)
    for index, argument in enumerate(args):
        if argument == "-include-pch" or (
            argument == "-include" and "SharedPrecompiledHeaders" in args[index + 1]
        ):
            args[index:index + 2] = ["-include", str(source / "WebCorePrefix.h")]
    with output_object.with_suffix(".log").open("w") as log:
        subprocess.run(args, cwd=source, stdout=log, stderr=subprocess.STDOUT, check=True)
    objects[output_object.name] = output_object

index = next(i for i, line in enumerate(logs) if line.startswith("Ld ") and "/WebCore.framework/WebCore " in line)
args = shlex.split(logs[index + 2])
filelist = args.index("-filelist") + 1
inputs = Path(args[filelist]).read_text().splitlines()
assert objects.keys() <= {Path(item).name for item in inputs}
adjusted = output / "WebCore.LinkFileList"
adjusted.write_text("".join(f"{objects.get(Path(item).name, item)}\n" for item in inputs))
args[filelist] = str(adjusted)
args[args.index("-o") + 1] = str(output / "WebCore")
if "-dependency_info" in args:
    args[args.index("-dependency_info") + 2] = str(output / "link-dependencies.dat")
with (output / "WebCore.link.log").open("w") as log:
    subprocess.run(args, cwd=source, stdout=log, stderr=subprocess.STDOUT, check=True)
