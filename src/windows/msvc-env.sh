#!/usr/bin/env bash
# MSVC x64 environment discovery and batch runner for Windows dev shells.
# Source it: `source src/windows/msvc-env.sh`
#
# Exports CMAKE, NINJA, VCVARS and defines run_in_msvc "<batch command>" ...
# The same helper the JUCE workspace uses; kept here so this section's pages and
# the machine agree on one implementation.
#
# Why a runner at all: vcvars64.bat is a batch file that sets the environment of the
# cmd process it runs in. `call` it from bash and bash either loses the changes or
# imports Windows-format PATH entries it cannot use. So the batch commands go to cmd,
# one cmd process per invocation, and only their exit status comes back.

_wg="$HOME/AppData/Local/Microsoft/WinGet/Packages"
_wg_cmake=$(ls -d "$_wg"/Kitware.CMake_*/cmake-*-windows-x86_64/bin/cmake.exe 2>/dev/null | head -1)
_wg_ninja=$(ls -d "$_wg"/Ninja-build.Ninja_*/ninja.exe 2>/dev/null | head -1)

_pick() {  # $1 = command name, rest = candidate paths, tried in order
    local name="$1"; shift
    local p
    if command -v "$name" >/dev/null 2>&1; then command -v "$name"; return 0; fi
    for p in "$@"; do [ -f "$p" ] && { echo "$p"; return 0; }; done
    return 1
}

CMAKE=$(_pick cmake "/c/Program Files/CMake/bin/cmake.exe" "${_wg_cmake:-/nonexistent}") || {
    echo "ERROR: cmake not found. Install: winget install Kitware.CMake" >&2; return 1 2>/dev/null || exit 1; }

NINJA=$(_pick ninja "/c/Program Files/Ninja/ninja.exe" "${_wg_ninja:-/nonexistent}") || {
    echo "ERROR: ninja not found. Install: winget install Ninja-build.Ninja" >&2; return 1 2>/dev/null || exit 1; }

VCVARS=""
# Newest toolchain wins: VS 2026 lives under the major-version folder `18`, and in
# 64-bit Program Files rather than the (x86) one that 2022 still uses.
for _base in "/c/Program Files/Microsoft Visual Studio/18" \
             "/c/Program Files (x86)/Microsoft Visual Studio/18" \
             "/c/Program Files/Microsoft Visual Studio/2022" \
             "/c/Program Files (x86)/Microsoft Visual Studio/2022"; do
    for _ed in BuildTools Community Professional Enterprise; do
        if [ -f "$_base/$_ed/VC/Auxiliary/Build/vcvars64.bat" ]; then
            VCVARS="$_base/$_ed/VC/Auxiliary/Build/vcvars64.bat"; break 2
        fi
    done
done

# run_in_msvc "<batch command>" ... — each argument is one cmd line, and any failure
# stops the sequence, so a two-argument configure + build call cannot run the build
# against a half-written cache.
run_in_msvc() {
    if [ -z "$VCVARS" ]; then
        echo "ERROR: no Visual Studio C++ workload found (looked in VS 2026 and 2022)." >&2
        echo "Install: winget install Microsoft.VisualStudio.Community --override \"--wait --passive --add Microsoft.VisualStudio.Workload.NativeDesktop --includeRecommended\"" >&2
        return 1
    fi
    local bat
    bat=$(cygpath -u "$(cmd //c echo "%TEMP%" 2>/dev/null | tr -d '\r')")/msvc-env-$$.bat
    {
        printf '@echo off\r\n'
        # Never pipe this call (`... | more`, `... | findstr`): a piped `call` runs in a
        # child context and the environment it sets is discarded. Redirection alone is safe.
        printf 'call "%s" >NUL || exit /b 1\r\n' "$(cygpath -w "$VCVARS")"
        local c
        for c in "$@"; do printf '%s || exit /b 1\r\n' "$c"; done
    } > "$bat"
    cmd //c "$(cygpath -w "$bat")"
    local rc=$?
    rm -f "$bat"
    return $rc
}
