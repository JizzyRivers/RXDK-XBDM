#!/bin/bash
# Build xbdm.dll with the RXDK LLVM toolchain.
#   ./build.sh            -> out/xbdm.dll (ready to install), out/xbdm.map
# Paths that can be overridden:
#   RXDK_LLVM       toolchain folder (holds bin/clang)
#   RXDK_LIBS_ROOT  RXDK-Libs checkout: libxnet sources and the kernel-side headers
#   RXDK_LIB_DIR    folder with libkernel/libxapi/libc/libcompat (.lib)
# libxnet is built with XNET_FEATURE_IPCFG (the 5849 stack); XNET_LEGACY=1 builds the older 4400 stack.
# XNET_TRACE=1    libxnet trace/debug output (checked-build text)
# XNET_ASSERT=1   libxnet ASSERT and leak-tracking checks
# XNET_CHECKED=1  libxnet with DBG=1 (ASSERT, TRACE, STATS and winsock parameter checks)
set -e
cd "$(dirname "$0")"

: "${RXDK_LLVM:=/c/ProgramData/RXDK/llvm/xbox-windows-x64}"
if [ -z "$RXDK_LIBS_ROOT" ]; then
  for d in ../RXDK-Libs ../rxdk-libs; do
    [ -d "$d/libs/libxnet" ] && { RXDK_LIBS_ROOT="$(cd "$d" && pwd)"; break; }
  done
fi
[ -d "$RXDK_LIBS_ROOT/libs/libxnet" ] || { echo "RXDK-Libs not found; clone it next to this repository or set RXDK_LIBS_ROOT" >&2; exit 1; }
if [ -z "$RXDK_LIB_DIR" ]; then
  # A locally built dist wins over the published SDK libraries.
  for d in "$RXDK_LIBS_ROOT/dist/lib" "$RXDK_LIBS_ROOT/sdk/lib"; do
    [ -f "$d/libkernel.lib" ] && { RXDK_LIB_DIR="$d"; break; }
  done
fi
[ -f "$RXDK_LIB_DIR/libkernel.lib" ] || { echo "no libkernel.lib in '$RXDK_LIB_DIR'; set RXDK_LIB_DIR" >&2; exit 1; }
CLANG="$RXDK_LLVM/bin/clang"
CLANG_RES="$(ls -d "$RXDK_LLVM"/lib/clang/*/ | head -n1)"; CLANG_RES="${CLANG_RES%/}"
export RXDK_LIBS_ROOT CLANG CLANG_RES

# Compile one debug-monitor source.  usage: compile_monitor file.c [extra flags]
# stdcall is the default calling convention, and SSE/MMX stay off because the
# monitor runs in kernel context, where the FPU state belongs to the title.
compile_monitor() {
  local X="$RXDK_LIBS_ROOT/libs/libxapi" f=$1; shift
  "$CLANG" --target=i686-pc-windows-msvc -march=pentium3 -mno-sse -mno-mmx -fms-extensions -fms-compatibility -fno-builtin -ffreestanding -w \
   -D_X86_=1 -Di386=1 -DSTD_CALL -D_INTEGRAL_MAX_BITS=64 -DDEVKIT -DDEVL=1 -DFASTCALL=__fastcall \
   -include src/compat/crt/stddef.h -include src/compat/dmcompat.h -Xclang -fdefault-calling-conv=stdcall \
   -D_XBOX -DXBOX -DNTOS_KERNEL_RUNTIME=1 -DWIN32=100 -D_WIN32_WINNT=0x0500 -DWINVER=0x0500 \
   -I src/xbdm -I src/compat/crt -I src/compat/nt \
   -I "$X/support/inc/ntos" -I "$X/support/inc" -I "$X/support/crypto" -I "$X/internal" -I "$X/nt" \
   -I "$RXDK_LIBS_ROOT/shared/include" -I "$X/rtl" -I "$X/rtl/i386" \
   -Wno-incompatible-pointer-types -Wno-incompatible-function-pointer-types -Wno-int-conversion -Wno-implicit-function-declaration -ferror-limit=15 "$f" "$@"
}

# Compile one libxnet source in XNET_BUILD_LIBM mode (the monitor's own net stack).
compile_net() {
  local R="$RXDK_LIBS_ROOT" f=$1 std; shift
  case $f in *.cpp) std="-std=c++17 -fno-exceptions -fno-rtti -nostdinc++ -x c++";; *) std="-std=c17";; esac
  "$CLANG" --target=i686-pc-windows-msvc -march=pentium3 -mno-sse -mno-mmx $std -DXNET_BUILD_LIBM=1 $([ -z "$XNET_LEGACY" ] && echo -DXNET_FEATURE_IPCFG) ${XNET_TRACE:+-DXNET_FEATURE_TRACE} ${XNET_CHECKED:+-DDBG=1} ${XNET_STATS:+-DXNET_FEATURE_STATS} ${XNET_ASSERT:+-DXNET_FEATURE_ASSERT -fmacro-prefix-map=$(cygpath -m "$R" 2>/dev/null || echo "$R")/libs/libxnet/net/=d:\\xbox-dec03\\private\\ntos\\net\\} -ffreestanding -fno-stack-protector -fdata-sections -ffunction-sections -nostdinc -fms-extensions -fms-compatibility -fasm-blocks -fno-operator-names -fno-sanitize=undefined -fno-builtin -mno-stack-arg-probe -fwrapv -Wno-everything -D_XAPI_ -Xclang -fdefault-calling-conv=stdcall \
   -include "$R/libs/libxnet/site/cdecl_libc.h" -include picolibc.h -include "$R/libs/libxapi/site/profile.h" -include src/compat/bridge_xnetm.h \
   -I src/compat/override -I "$R/libs/libxnet/net" -I "$R/libs/libxnet/inc" -I "$R/libs/libxnet/lib" -I "$R/libs/libxnet/site" -I "$R/shared/include" -I "$R/libs/libxapi/internal" -I "$R/libs/libxapi/internal/shims" -I "$R/libs/libxapi/support/inc" -I "$R/libs/libxapi/support/inc/ntos" -I "$R/libs/libxapi/nt" -I "$R/libs/libxapi/rtl/inc" -I "$R/libs/libxapi/port" -I "$R/libs/libxapi/site" -I "$R/build/generated" -I "$R/vendor/picolibc/libc/include" -I "$R/vendor/picolibc/libc/machine/x86" \
   -isystem "$CLANG_RES/include" -ferror-limit=10 "$f" "$@"
}
export -f compile_monitor compile_net

echo "toolchain: $RXDK_LLVM"; echo "rxdk-libs: $RXDK_LIBS_ROOT"; echo "libraries: $RXDK_LIB_DIR"
rm -rf obj out
mkdir -p obj/net out
JOBS=${JOBS:-$(nproc 2>/dev/null || echo 4)}
N="$RXDK_LIBS_ROOT/libs/libxnet"
{
  for f in src/xbdm/*.c src/rtl/*.c; do printf 'compile_monitor\0%s\0-c\0-o\0obj/%s.o\0' "$f" "$(basename "$f" .c)"; done
  if [ -z "$XNET_REF" ]; then
    for f in "$N"/net/*.cpp "$N/lib/tcpipxsum.c"; do n=$(basename "$f"); printf 'compile_net\0%s\0-c\0-o\0obj/net/%s.o\0' "$f" "${n%.*}"; done
  fi
} | xargs -0 -n 5 -P "$JOBS" bash -c '"$0" "$@"'
"$CLANG" --target=i686-pc-windows-msvc -c src/xbdm/i386/xbdm_asm.S -o obj/xbdm_asm.o
PY=${PYTHON:-python}
"$PY" tools/mkver.py obj/xbdm_ver.res

# Link the monitor (no /force: every symbol must resolve).
"$RXDK_LLVM/bin/lld" -flavor link -dll -machine:x86 -nodefaultlib -subsystem:native -safeseh:no -base:0x400000 -align:32 -filealign:32 -fixed:no -opt:ref -merge:.rdata=.text -out:obj/xbdm.dll -map:out/xbdm.map -def:src/xbdm/xbdm.def -entry:DmEntryPoint \
  obj/*.o ${XNET_REF:-obj/net/*.o} "$RXDK_LIB_DIR/libkernel.lib" "$RXDK_LIB_DIR/libxapi.lib" "$RXDK_LIB_DIR/libc.lib" "$RXDK_LIB_DIR/libcompat.lib" "$CLANG_RES/lib/windows/libclang_rt.builtins-i386.a" obj/xbdm_ver.res

"$PY" tools/postlink.py obj/xbdm.dll
"$PY" tools/pe_fix.py obj/xbdm.dll out/xbdm.dll
"$PY" tools/check.py out/xbdm.dll out/xbdm.map src/xbdm/xbdm.def
echo "built out/xbdm.dll ($(wc -c < out/xbdm.dll) bytes)"
