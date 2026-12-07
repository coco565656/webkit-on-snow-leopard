from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import shlex
import subprocess

root = Path("/tmp/wk-engine")
build = root / "jsc-field-build"
source = root / "jsc-field-source"
candidate = root / "jsc-static-blocks-source"
commands = subprocess.check_output(["ninja", "-t", "commands", "jsc"], cwd=build, text=True).splitlines()

def check(relative_path):
    unity_dir = build / "DerivedSources/JavaScriptCore/unified-sources"
    unity = next(path for path in unity_dir.glob("*.cpp") if f'"{relative_path}"' in path.read_text())
    line = next(line for line in commands if line.startswith("/usr/bin/c++ ") and line.endswith(f" -c {unity}"))
    command = shlex.split(line)
    command = [argument.replace(str(source), str(candidate)) for argument in command[:command.index("-o")]]
    target = candidate / "Source/JavaScriptCore" / relative_path
    command.extend(["-fsyntax-only", str(target)])
    result = subprocess.run(command, cwd=build, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print(f"{relative_path}: {result.returncode}", flush=True)
    print(result.stdout, flush=True)
    return result.returncode

with ThreadPoolExecutor(max_workers=2) as tasks:
    exits = list(tasks.map(check, ["parser/Parser.cpp", "bytecompiler/NodesCodegen.cpp"]))
raise SystemExit(any(exits))
