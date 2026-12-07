from pathlib import Path

path = Path("/tmp/wk-engine/jsc-field-source/Source/JavaScriptCore/jsc.cpp")
source = path.read_text()
source = source.replace("#if OS(DARWIN)\n#include <wtf/spi/darwin/ProcessMemoryFootprint.h>", "#if OS(DARWIN) && !defined(WK610_TIGER)\n#include <wtf/spi/darwin/ProcessMemoryFootprint.h>")
source = source.replace("#if OS(DARWIN) || OS(LINUX)\nstruct MemoryFootprint", "#if (OS(DARWIN) && !defined(WK610_TIGER)) || OS(LINUX)\nstruct MemoryFootprint")
path.write_text(source)
