from pathlib import Path

path = Path("/tmp/wk-engine/jsc-field-source/Source/JavaScriptCore/runtime/MachineContext.h")
source = path.read_text()
context_fields = {
    "esp": ("r1", "The PowerPC stack pointer identifies its frame record."),
    "eip": ("srr0", ""),
    "edx": ("r4", ""),
}
context_functions = {"esp": "framePointerImpl(PlatformRegisters&", "eip": "instructionPointerImpl(PlatformRegisters&"}
for intel, (powerpc, comment) in context_fields.items():
    old = f"return reinterpret_cast<void*&>(regs.{intel});"
    index = source.index(old, source.index(f"static inline void*& {context_functions[intel]}") if intel != "edx" else source.index("inline void*& argumentPointer<1>(PlatformRegisters& regs)"))
    where = source.index("\n#else\n#error Unknown Architecture", index)
    note = f"    // {comment}\n" if comment else ""
    source = source[:where] + f"\n#elif CPU(PPC)\n{note}    return reinterpret_cast<void*&>(regs.{powerpc});" + source[where:]
source = source.replace("machineContext->__ss", "darwinThreadState(machineContext)")
anchor = "template<typename T = void*> T stackPointer(const PlatformRegisters&);"
source = source.replace(anchor, """#if OS(DARWIN) && HAVE(MACHINE_CONTEXT)
static inline PlatformRegisters& darwinThreadState(const mcontext_t& context)
{
#if CPU(PPC) && __ENVIRONMENT_MAC_OS_X_VERSION_MIN_REQUIRED__ < 1050
    return context->ss;
#else
    return context->__ss;
#endif
}
#endif

""" + anchor)
path.write_text(source)
