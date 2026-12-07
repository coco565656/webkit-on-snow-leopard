from pathlib import Path

posix = Path("/tmp/wk-engine/jsc-field-source/Source/WTF/wtf/posix")
allocator = posix / "OSAllocatorPOSIX.cpp"
source = allocator.read_text()
assert source.count("#elif HAVE(MADV_FREE_REUSE)") == 2
source = source.replace("HAVE(MADV_FREE_REUSE)", "HAVE(MADV_FREE_REUSE) && defined(MADV_FREE_REUSE) && defined(MADV_FREE_REUSABLE)")
allocator.write_text(source)

filesystem = posix / "FileSystemPOSIX.cpp"
source = filesystem.read_text()
include = "#include <wtf/text/WTFString.h>"
assert source.count(include) == 1
source = source.replace(include, include + """

#if OS(DARWIN)
#include <AvailabilityMacros.h>
#if MAC_OS_X_VERSION_MIN_REQUIRED < 1050
#include <sys/attr.h>
#endif
#endif""")
start = source.index("#if OS(DARWIN) || OS(OPENBSD)", source.index("Optional<WallTime> getFileCreationTime"))
end = source.index("\n#else", start)
source = source[:start] + """#if OS(DARWIN) || OS(OPENBSD) || OS(NETBSD) || OS(FREEBSD)
    CString fsRep = fileSystemRepresentation(path);

    if (!fsRep.data() || fsRep.data()[0] == '\\0')
        return WTF::nullopt;

#if OS(DARWIN) && MAC_OS_X_VERSION_MIN_REQUIRED < 1050
    struct attrlist attributes = { };
    attributes.bitmapcount = ATTR_BIT_MAP_COUNT;
    attributes.commonattr = ATTR_CMN_CRTIME;
    struct {
        uint32_t length;
        struct timespec time;
    } result;
    if (getattrlist(fsRep.data(), &attributes, &result, sizeof(result), 0))
        return WTF::nullopt;
    return WallTime::fromRawSeconds(result.time.tv_sec);
#else
    struct stat fileInfo;

    if (stat(fsRep.data(), &fileInfo))
        return WTF::nullopt;

    return WallTime::fromRawSeconds(fileInfo.st_birthtime);
#endif""" + source[end:]
filesystem.write_text(source)
