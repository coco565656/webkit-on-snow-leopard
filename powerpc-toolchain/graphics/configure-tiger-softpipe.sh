#!/bin/bash
set -euo pipefail

source_dir=${1:?Pass an extracted Mesa source tree}
build_dir=${2:?Pass an absolute build directory}
compiler=${3:?Pass the cross-compiler directory}
meson_modules=${4:?Pass the Meson Python module directory}
legacy_root=${5:?Pass the directory containing legacy-support and libLegacySupport.a}
sdk="$compiler/../sdk/MacOSX10.4u.sdk"
frameworks="$sdk/System/Library/Frameworks"
tiger_libgcc="$sdk/usr/lib/gcc/powerpc-apple-darwin8/4.0.1/libgcc.a"

# OSMesa never creates a Cocoa window. Permit an offscreen build without
# requiring an Objective-C compiler or ARC in the Darwin 8 SDK.
python3 - "$source_dir" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1])
path = source / "meson.build"
text = path.read_text()
original = """  add_languages('objc', native : false)
  add_project_arguments('-fobjc-arc', language : 'objc')"""
replacement = """  if get_option('platforms').contains('apple')
    add_languages('objc', native : false)
    add_project_arguments('-fobjc-arc', language : 'objc')
  endif"""
if original in text:
    text = text.replace(original, replacement, 1)
elif replacement not in text:
    raise SystemExit("Mesa Darwin initialization changed")

# The cross driver's link probes permit conversion warnings by default.
for signature in ("GNU", "BSD"):
    original = f"args : pre_args,\n    name : '{signature} qsort_r'"
    replacement = f"args : pre_args + ['-Werror'],\n    name : '{signature} qsort_r'"
    if original in text:
        text = text.replace(original, replacement, 1)
    elif replacement not in text:
        raise SystemExit(f"Mesa {signature} qsort_r probe changed")
if text != path.read_text():
    path.write_text(text)

# Tiger exposes HOST_VM_INFO through the 32-bit host_statistics API.
path = source / "src/util/os_misc.c"
text = path.read_text()
original = """   vm_statistics64_data_t vm_stats;
   mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
   if (host_statistics64(mach_host_self(), HOST_VM_INFO,
         (host_info64_t)&vm_stats, &count) != KERN_SUCCESS) {
      return false;
   }"""
replacement = ("#if defined(HOST_VM_INFO64_COUNT)\n" + original + """
#else
   vm_statistics_data_t vm_stats;
   mach_msg_type_number_t count = HOST_VM_INFO_COUNT;
   mach_port_t host = mach_host_self();
   kern_return_t result = host_statistics(host, HOST_VM_INFO,
         (host_info_t)&vm_stats, &count);
   mach_port_deallocate(mach_task_self(), host);
   if (result != KERN_SUCCESS)
      return false;
#endif""")
if replacement not in text:
    if original not in text:
        raise SystemExit("Mesa Apple memory statistics implementation changed")
    text = text.replace("#    include <mach/mach_host.h>",
                        "#    include <mach/mach.h>\n#    include <mach/mach_host.h>", 1)
    path.write_text(text.replace(original, replacement, 1))

# GL_UNSIGNED_BYTE exposes component bytes in the requested order on every CPU.
path = source / "src/gallium/frontends/osmesa/osmesa.c"
text = path.read_text()
updated = text
for ordered, reversed_order in (("R8G8B8A8", "A8B8G8R8"),
                                ("B8G8R8A8", "A8R8G8B8"),
                                ("A8R8G8B8", "B8G8R8A8")):
    replacement = f"         return PIPE_FORMAT_{ordered}_UNORM;"
    original = f"""#if UTIL_ARCH_LITTLE_ENDIAN
{replacement}
#else
         return PIPE_FORMAT_{reversed_order}_UNORM;
#endif"""
    if original in updated:
        updated = updated.replace(original, replacement, 1)
    elif replacement not in updated:
        raise SystemExit(f"Mesa {ordered} buffer format selection changed")
if text != updated:
    path.write_text(updated)
PY

# The Tiger C++ runtime provides the exception through the C++ ABI, while
# libstdc++ headers used by the compiler also reference the newer std entry.
cat > "$build_dir-array-length.cpp" <<'CPP'
extern "C" [[noreturn]] void __cxa_throw_bad_array_new_length();

namespace std {
[[noreturn]] void __throw_bad_array_new_length()
{
    __cxa_throw_bad_array_new_length();
}
}
CPP
"$compiler/ppc-ld64-g++" -c "$build_dir-array-length.cpp" -o "$build_dir-array-length.o"

# Meson filters framework search paths from raw compiler flags. Keep the
# SDK path in the driver and preserve its argument order for linker probes.
for driver in ppc-ld64-gcc ppc-ld64-g++; do
  wrapper="$build_dir-$driver"
  temporary_wrapper=$(mktemp "$wrapper.XXXXXXXX")
  {
    printf '#!/bin/bash\narray_length_runtime=%q\n' "$build_dir-array-length.o"
    printf 'tiger_libgcc=%q\n' "$tiger_libgcc"
    cat <<'WRAPPER'
args=()
shared=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    -shared)
      shared=1
      args+=(-dynamiclib "$array_length_runtime")
      ;;
    @rpath/*) args+=("@loader_path/${1#@rpath/}") ;;
    -Wl,-force_load)
      shift
      args+=("-Wl,-force_load,${1:?Missing archive for -force_load}")
      ;;
    *) args+=("$1") ;;
  esac
  shift
done
if [ "$shared" -eq 1 ]; then
  args+=("$tiger_libgcc")
fi
WRAPPER
    printf 'exec %q "${args[@]}" %q\n' "$compiler/$driver" "-F$frameworks"
  } > "$temporary_wrapper"
  chmod +x "$temporary_wrapper"
  mv -f "$temporary_wrapper" "$wrapper"
done

cat > "$build_dir-tiger.ini" <<INI
[binaries]
c = '$build_dir-ppc-ld64-gcc'
cpp = '$build_dir-ppc-ld64-g++'
ar = '$compiler/powerpc-apple-darwin8-ar'
ranlib = '$compiler/powerpc-apple-darwin8-ranlib'
strip = '$compiler/powerpc-apple-darwin8-strip'

[host_machine]
system = 'darwin'
cpu_family = 'ppc'
cpu = '7400'
endian = 'big'

[properties]
needs_exe_wrapper = true

[built-in options]
c_args = ['-mcpu=7400', '-I$legacy_root/legacy-support/include']
cpp_args = ['-mcpu=7400', '-I$legacy_root/legacy-support/include']
c_link_args = ['-Wl,-undefined,error', '$legacy_root/libLegacySupport.a']
cpp_link_args = ['-Wl,-undefined,error', '$legacy_root/libLegacySupport.a']
INI

PYTHONPATH="$meson_modules" python3 -m mesonbuild.mesonmain setup "$build_dir" "$source_dir" \
    --cross-file "$build_dir-tiger.ini" -Dplatforms= -Dgallium-drivers=softpipe -Dvulkan-drivers= \
    -Dosmesa=true -Dllvm=disabled -Dglx=disabled -Degl=disabled -Dgles1=disabled -Dgles2=disabled \
    -Dshared-glapi=disabled -Dgbm=disabled -Dzstd=disabled -Dlibunwind=disabled -Dbuildtype=release
