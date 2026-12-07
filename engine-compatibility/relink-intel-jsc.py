from pathlib import Path
import shlex
import subprocess
import sys

engine, directory = map(Path, sys.argv[1:3])
build_log = sys.argv[3]
line = next(line for line in (engine / build_log).read_text().splitlines()
            if "/scoped-jsc-linker++ " in line and " -dynamiclib " in line)
args = shlex.split(line)
args.remove("-fobjc-link-runtime")
for i, arg in enumerate(args):
    if arg.startswith("-Wl,-exported_symbols_list,"):
        args[i] = f"-Wl,-exported_symbols_list,{engine.parent.parent / 'jsc-extra3.exp'}"
args += [f"-Wl,-force_load,{engine / 'libarclite-jsc.a'}", "-framework", "CoreServices"]
subprocess.run(args, cwd=directory, check=True)
