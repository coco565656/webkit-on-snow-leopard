from pathlib import Path

file = Path("/tmp/wk-engine/jsc-field-source/Source/JavaScriptCore/llint/LowLevelInterpreter32_64.asm")
source = file.read_text()
before = "    loadp Callee[cfr], t1"
assert source.count(before) == 2
file.write_text(source.replace(before, "    loadp Callee + PayloadOffset[cfr], t1"))
