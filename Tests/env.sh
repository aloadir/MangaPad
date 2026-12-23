. "$(dirname "${BASH_SOURCE[0]}")/../tools/common.sh"; cd "$ROOT/Tests"; mkdir -p bin
G=$TC/gnustep; H=$TC/host; T=/tmp/mangapad-tests; mkdir -p $T
[ -n "$LLD_BIN" ] && [ -x "$LLD_BIN" ] || { echo "Missing ld.lld. Install test prerequisites with: sudo apt install lld"; return 1 2>/dev/null || exit 1; }
[ -f "$G/lib/libgnustep-base.so" ] || { echo "GNUstep test runtime is not installed. Run tools/setup-tests.sh first."; return 1 2>/dev/null || exit 1; }
[ -f "$H/lib/libcurl.a" ] && [ -f "$H/lib/libmbedtls.a" ] || { echo "Host test libraries are missing. Run tools/setup-tests.sh first."; return 1 2>/dev/null || exit 1; }
export LD_LIBRARY_PATH="$G/lib:$TC/lib" LANG=C.UTF-8; unset HTTPS_PROXY https_proxy HTTP_PROXY http_proxy ALL_PROXY all_proxy
[ -d data/lib ] || python3 make_data.py
OBJC="clang -g -fobjc-runtime=gnustep-2.0 -fobjc-arc -fblocks -fexceptions -fconstant-string-class=NSConstantString -DGNUSTEP -D_NATIVE_OBJC_EXCEPTIONS -include $TC/include/dispatch/dispatch.h -I../App -I$G/include -I$TC/include -I$H/include -Wno-everything -fuse-ld=$LLD_BIN"
LIBS="-L$G/lib -L$TC/lib -lgnustep-base -lobjc -ldispatch -lz -lpthread -lm"
