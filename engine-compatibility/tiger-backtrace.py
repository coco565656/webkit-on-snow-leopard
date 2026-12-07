from pathlib import Path

path = Path("/tmp/wk-engine/jsc-field-source/Source/WTF/wtf/PlatformHave.h")
source = path.read_text()
old = """#if OS(DARWIN) || (OS(LINUX) && defined(__GLIBC__) && !defined(__UCLIBC__) && !CPU(MIPS))
#define HAVE_BACKTRACE 1
#endif"""
new = """#if (OS(DARWIN) && __has_include(<execinfo.h>)) || (OS(LINUX) && defined(__GLIBC__) && !defined(__UCLIBC__) && !CPU(MIPS))
#define HAVE_BACKTRACE 1
#endif"""
assert source.count(old) == 1
path.write_text(source.replace(old, new))
