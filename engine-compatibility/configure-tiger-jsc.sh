#!/bin/bash
set -euo pipefail
cd /tmp/wk-engine
stage=$PWD
cmake -G Ninja -S jsc-field-source -B jsc-tiger-native-build \
    -DCMAKE_TOOLCHAIN_FILE="$stage/tiger.cmake" \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=EXECUTABLE \
    -DPORT=JSCOnly -D WK610_TIGER_ICU=ON -DCMAKE_BUILD_TYPE=Release \
    -DENABLE_STATIC_JSC=ON -DENABLE_JIT=OFF -DENABLE_C_LOOP=ON \
    -DENABLE_SAMPLING_PROFILER=OFF -DUSE_SYSTEM_MALLOC=ON \
    -DCMAKE_C_FLAGS="-I$stage/legacy-support/include" \
    -DCMAKE_CXX_FLAGS="-mone-byte-bool -I$stage/legacy-support/include" \
    -DCMAKE_EXE_LINKER_FLAGS="$stage/libLegacySupport.a" \
    -DICU_INCLUDE_DIR="$stage/icu64-header-source/source/common" \
    -DICU_UC_LIBRARY_RELEASE="$stage/icu-tiger-jsc/libicuuc.a" \
    -DICU_I18N_LIBRARY_RELEASE="$stage/icu-tiger-jsc/libicui18n.a" \
    -DICU_DATA_LIBRARY_RELEASE="$stage/icu-tiger-data/libicudata.a"
