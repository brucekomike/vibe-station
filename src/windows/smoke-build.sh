#!/usr/bin/env bash
# Prove the cmake + ninja + MSVC chain works end to end, in a throwaway tree.
# Usage: bash src/windows/smoke-build.sh
#
# Nothing here needs elevation, and nothing outside $tmp is touched. The point is the
# combination: cmake has to find a compiler, ninja has to drive it, and cl has to link
# against the Windows SDK — all of that only exists inside the vcvars environment.
set -euo pipefail
cd "$(dirname "$0")/../.."        # repo root
source src/windows/msvc-env.sh

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ws=$(cygpath -w "$tmp")

cat > "$tmp/hello.cpp" <<'EOF'
#include <cstdio>
int main() { std::printf("msvc=%d\n", _MSC_VER); }
EOF

cat > "$tmp/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.22)
project(smoke LANGUAGES CXX)
add_executable(smoke hello.cpp)
EOF

run_in_msvc \
    "\"$(cygpath -w "$CMAKE")\" -S \"$ws\" -B \"$ws/build\" -G Ninja -DCMAKE_BUILD_TYPE=Release" \
    "\"$(cygpath -w "$CMAKE")\" --build \"$ws/build\""

echo "---- cache decisions ----"
grep -aE '^CMAKE_(CXX_COMPILER|GENERATOR):' "$tmp/build/CMakeCache.txt"
echo "---- run ----"
"$tmp/build/smoke.exe"
