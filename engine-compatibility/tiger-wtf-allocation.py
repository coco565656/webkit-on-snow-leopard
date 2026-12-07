from pathlib import Path

root = Path("/tmp/wk-engine/jsc-field-source")
path = root / "Source/WTF/wtf/FastMalloc.cpp"
source = path.read_text()
source = source.replace("#if OS(WINDOWS)\n#include <malloc.h>\n#endif", "#if OS(WINDOWS)\n#include <malloc.h>\n#elif OS(DARWIN)\n#include <malloc/malloc.h>\n#endif", 1)
source = source.replace("#if OS(DARWIN)\n    return malloc_good_size(bytes);", "#if defined(WK610_TIGER)\n    auto* zone = malloc_default_zone();\n    return zone->good_size(zone, bytes);\n#elif OS(DARWIN)\n    return malloc_good_size(bytes);", 1)
path.write_text(source)

path = root / "Source/cmake/OptionsJSCOnly.cmake"
source = path.read_text()
source = source.replace("add_definitions(-DHAVE_MACH_EXCEPTIONS=0)", "add_definitions(-DHAVE_MACH_EXCEPTIONS=0 -DWK610_TIGER=1)")
path.write_text(source)
