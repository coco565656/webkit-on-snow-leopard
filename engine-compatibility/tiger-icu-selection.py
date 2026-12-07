from pathlib import Path

folder = Path("/tmp/wk-engine/jsc-field-source/Source/cmake")
filename = folder / "WebKitFindPackage.cmake"
updated = filename.read_text()
updated = updated.replace('if (APPLE AND "${package}" STREQUAL "ICU")', 'if (APPLE AND NOT WK610_TIGER_ICU AND "${package}" STREQUAL "ICU")')
filename.write_text(updated)

filename = folder / "OptionsJSCOnly.cmake"
updated = filename.read_text()
updated = updated.replace("if (APPLE)\n    add_definitions(-DU_DISABLE_RENAMING=1)", "if (APPLE AND NOT WK610_TIGER_ICU)\n    add_definitions(-DU_DISABLE_RENAMING=1)")
filename.write_text(updated)

filename = folder.parent / "WTF/wtf/PlatformJSCOnly.cmake"
source = filename.read_text()
source = source.replace("elseif (APPLE)\n    file(COPY mac/MachExceptions.defs", "elseif (APPLE AND NOT WK610_TIGER_ICU)\n    file(COPY mac/MachExceptions.defs")
filename.write_text(source)

filename = folder / "OptionsJSCOnly.cmake"
source = filename.read_text()
source = source.replace("add_definitions(-DBUILDING_JSCONLY__)", "add_definitions(-DBUILDING_JSCONLY__)\nif (WK610_TIGER_ICU)\n    add_definitions(-DHAVE_MACH_EXCEPTIONS=0)\nendif ()")
filename.write_text(source)

filename = folder.parent / "WTF/wtf/PlatformHave.h"
source = filename.read_text()
source = source.replace("#if OS(DARWIN) && __has_include(<mach/mach_exc.defs>) && !PLATFORM(GTK)", "#if !defined(HAVE_MACH_EXCEPTIONS) && OS(DARWIN) && __has_include(<mach/mach_exc.defs>) && !PLATFORM(GTK)")
filename.write_text(source)
