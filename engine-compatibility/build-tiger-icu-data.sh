#!/bin/bash
set -euo pipefail
cd /tmp/wk-engine
stage=icu-tiger-data
mkdir -p "$stage"
icu-host/bin/icupkg -tb icu-src/source/data/in/icudt64l.dat "$stage/icudt64b.dat"
python3 - "$stage" <<'PY'
from pathlib import Path
from struct import iter_unpack
from sys import argv

stage = Path(argv[1])
data = bytearray((stage / "icudt64b.dat").read_bytes())
data.extend(bytes((-len(data)) % 4))
with (stage / "icudt64b.s").open("w") as output:
    output.write(".const\n.align 4\n.globl _icudt64_dat\n_icudt64_dat:\n")
    for offset in range(0, len(data), 128):
        values = iter_unpack(">I", data[offset:offset + 128])
        output.write(".long " + ",".join(f"0x{value:08x}" for (value,) in values) + "\n")
PY
compiler/bin/powerpc-apple-darwin8-as -arch ppc -o "$stage/icudt64b.o" "$stage/icudt64b.s"
compiler/bin/powerpc-apple-darwin8-ar rcs "$stage/libicudata.a" "$stage/icudt64b.o"
compiler/bin/powerpc-apple-darwin8-ranlib "$stage/libicudata.a"
file "$stage/icudt64b.o"
ls -lh "$stage/libicudata.a"
