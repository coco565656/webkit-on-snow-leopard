from pathlib import Path

root = Path("/tmp/wk-engine")
directory = root / "jsc-field-source/Source"
structure = directory / "JavaScriptCore/runtime/Structure.cpp"
structure.write_text((root / "Structure.cpp.before-tiger-gc-test").read_text())
p = directory / "WTF/wtf/FastMalloc.cpp"
s = p.read_text()
start = s.index("void* fastAlignedMalloc(size_t alignment, size_t size)", s.index("#else\n\nvoid* fastAlignedMalloc"))
end = s.index("#endif // OS(WINDOWS)", start)
s = s[:start] + """void* fastAlignedMalloc(size_t alignment, size_t size)
{
    ASSERT_IS_WITHIN_LIMIT(size);
    void* result = tryFastAlignedMalloc(alignment, size);
    if (!result)
        CRASH();
    return result;
}

void* tryFastAlignedMalloc(size_t alignment, size_t size)
{
    FAIL_IF_EXCEEDS_LIMIT(size);
#if defined(WK610_TIGER)
    // Tiger's posix_memalign compatibility function only guarantees page
    // alignment. JavaScriptCore's MarkedBlock requires 16 KiB alignment.
    if (alignment < sizeof(void*) || (alignment & (alignment - 1)))
        return nullptr;
    if (size > std::numeric_limits<size_t>::max() - alignment - sizeof(void*))
        return nullptr;
    auto* allocation = static_cast<char*>(malloc(size + alignment + sizeof(void*)));
    if (!allocation)
        return nullptr;
    auto first = reinterpret_cast<uintptr_t>(allocation + sizeof(void*));
    auto aligned = (first + alignment - 1) & ~(alignment - 1);
    auto* result = reinterpret_cast<void**>(aligned);
    result[-1] = allocation;
    return result;
#else
    void* result = nullptr;
    posix_memalign(&result, alignment, size);
    return result;
#endif
}

void fastAlignedFree(void* p)
{
#if defined(WK610_TIGER)
    if (p)
        free(static_cast<void**>(p)[-1]);
#else
    free(p);
#endif
}

""" + s[end:]
p.write_text(s)
