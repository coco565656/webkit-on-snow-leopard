from pathlib import Path

root = Path("/tmp/wk-engine/jsc-field-source/Source/WTF/wtf")
path = root / "PlatformRegisters.h"
source = path.read_text()
source = source.replace("#include <mach/thread_act.h>\n#include <signal.h>", "#include <mach/thread_act.h>\n#include <signal.h>\n#if CPU(PPC)\n#include <sys/ucontext.h>\n#endif")
source = source.replace("    return ucontext->uc_mcontext->__ss;", "#if CPU(PPC) && defined(__ENVIRONMENT_MAC_OS_X_VERSION_MIN_REQUIRED__) && __ENVIRONMENT_MAC_OS_X_VERSION_MIN_REQUIRED__ < 1050\n    return ucontext->uc_mcontext->ss;\n#else\n    return ucontext->uc_mcontext->__ss;\n#endif")
path.write_text(source)

path = root / "Assertions.cpp"
source = path.read_text()
path.write_text(source.replace("#elif HAVE(ISDEBUGGERPRESENT)", "#elif OS(WINDOWS) && HAVE(ISDEBUGGERPRESENT)"))
