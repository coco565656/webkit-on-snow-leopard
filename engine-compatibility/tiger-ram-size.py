from pathlib import Path

path = Path("/tmp/wk-engine/jsc-field-source/Source/WTF/wtf/RAMSize.cpp")
source = path.read_text()
source = source.replace("#include <sys/sysinfo.h>\n#endif // OS(LINUX)", "#include <sys/sysinfo.h>\n#elif OS(DARWIN)\n#include <sys/sysctl.h>\n#endif")
source = source.replace("    return si.totalram * si.mem_unit;\n#else", """    return si.totalram * si.mem_unit;
#elif OS(DARWIN)
    uint64_t bytes = 0;
    size_t length = sizeof(bytes);
    if (!sysctlbyname("hw.memsize", &bytes, &length, nullptr, 0))
        return bytes > SIZE_MAX ? SIZE_MAX : static_cast<size_t>(bytes);

    unsigned int physicalMemory = 0;
    length = sizeof(physicalMemory);
    int mib[] = { CTL_HW, HW_PHYSMEM };
    if (!sysctl(mib, 2, &physicalMemory, &length, nullptr, 0))
        return physicalMemory;
    return 512 * MB;
#else""")
path.write_text(source)
