#!/bin/bash
set -euo pipefail

root=${1:?Pass the absolute toolchain directory}
workspace=${2:?Pass the absolute scratch directory}
mkdir -p "$workspace"
if [ ! -d "$workspace/compiler" ]; then
    cp -a "$root" "$workspace/compiler"
    sed -i \
        -e 's|^CC1PLUS=.*|CC1PLUS=$BASEDIR/bin/cc1plus|' \
        -e 's|^CXXINC=.*|CXXINC=$BASEDIR/include/c++|' \
        -e 's|^CXXSRC=.*|CXXSRC=$CXXINC|' \
        -e 's|^CXXSUPC=.*|CXXSUPC=$CXXINC|' \
        "$workspace/compiler/bin/ppc-ld64-g++"
fi
compiler="$workspace/compiler"
cat > "$workspace/tiger.cmake" <<CMAKE
set(CMAKE_SYSTEM_NAME Darwin)
set(CMAKE_SYSTEM_VERSION 8.11.0)
set(CMAKE_SYSTEM_PROCESSOR powerpc)
set(CMAKE_OSX_ARCHITECTURES ppc)
set(CMAKE_OSX_DEPLOYMENT_TARGET 10.4)
set(CMAKE_OSX_SYSROOT "$compiler/sdk/MacOSX10.4u.sdk")
set(CMAKE_C_COMPILER "$compiler/bin/ppc-ld64-gcc")
set(CMAKE_CXX_COMPILER "$compiler/bin/ppc-ld64-g++")
set(CMAKE_AR "$compiler/bin/powerpc-apple-darwin8-ar")
set(CMAKE_RANLIB "$compiler/bin/powerpc-apple-darwin8-ranlib")
set(CMAKE_FIND_ROOT_PATH "$compiler/sdk/MacOSX10.4u.sdk" "$workspace/icu-tiger")
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
CMAKE

cat > "$workspace/runtime.cpp" <<'CPP'
#include <cstdio>
#include <vector>

int main()
{
    const std::vector<int> values = { 2, 3, 5 };
    unsigned int byteOrder = 1;
    const bool bigEndian = !*reinterpret_cast<const unsigned char*>(&byteOrder);
    std::printf("vector=%lu pointer=%lu bigEndian=%d\n",
        static_cast<unsigned long>(values.size()), static_cast<unsigned long>(sizeof(void*)), bigEndian);
    return values.at(2) != 5 || sizeof(void*) != 4 || !bigEndian;
}
CPP
"$compiler/bin/ppc-ld64-g++" -std=c++17 -mcpu=7400 "$workspace/runtime.cpp" -o "$workspace/runtime"
