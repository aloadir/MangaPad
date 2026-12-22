#!/bin/bash
# Prepares everything needed to build MangaPad on Debian or Ubuntu: Apple's old linker, the iOS 9.3 SDK stubs,
# the signing tool, and curl, mbedTLS, zlib and libwebp compiled for armv7. Everything goes into .toolchain/.
# First install:  sudo apt install clang llvm cmake ninja-build autoconf automake libtool make git python3 \
#                     python3-jsonschema python3-jinja2 pkg-config libssl-dev libplist-dev uuid-dev
set -euo pipefail
. "$(dirname "$0")/common.sh"
for c in clang clang++ cmake ninja autoreconf git python3 make; do command -v $c >/dev/null || { echo "Missing: $c (see the list at the top of tools/setup.sh)"; exit 1; }; done
[ -n "$LLVM" ] || { echo "LLVM not found. Set LLVM_BIN to the folder with llvm-ar."; exit 1; }
export GIT_LFS_SKIP_SMUDGE=1
AR=$LLVM/llvm-ar; RANLIB=$LLVM/llvm-ranlib; IOS=$TC/ios; SDK=$TC/iPhoneOS9.3.sdk; mkdir -p "$TC/src" "$TC/bin" "$IOS/lib" "$IOS/include"

step "Sources"
get libdispatch https://github.com/swiftlang/swift-corelibs-libdispatch 0c24308df108631e981a640ac47c4dd563689320
get libtapi     https://github.com/tpoechtrager/apple-libtapi          2a5705470a92691520fa2ff589482ea6c4039740
get cctools     https://github.com/tpoechtrager/cctools-port           7c795a0577400813459beed403ac1399197cd9a5
get ldid        https://github.com/ProcursusTeam/ldid                  18255c55405ab1702d8677bf42018eadc76e0b87
get curl        https://github.com/curl/curl                           e84766b621302deca6061aa5687a24e73bfaabbe
get mbedtls     https://github.com/Mbed-TLS/mbedtls                    82e69999f91126589a28b70dd75b69fbcabe2711
git -C "$TC/src/mbedtls" submodule update -q --init --depth 1
get zlib        https://github.com/madler/zlib                         51b7f2abdade71cd9bb0e7a373ef2610ec6f9daf
get libwebp     https://github.com/webmproject/libwebp                 4fa21912338357f89e4fd51cf2368325b59e9bd9
if [ ! -d "$TC/src/sdks/iPhoneOS9.3.sdk" ]; then
  mkdir -p "$TC/src/sdks"; cd "$TC/src/sdks"; git init -q; git sparse-checkout set --no-cone '/iPhoneOS9.3.sdk/'
  git remote add origin https://github.com/theos/sdks 2>/dev/null || true; git config remote.origin.promisor true; git config remote.origin.partialclonefilter blob:none
  git fetch -q --depth 1 --filter=blob:none origin 0222fd5413cf4b9af096f37b4621afa2688572f7; git checkout -q FETCH_HEAD
fi

if [ ! -x "$TC/bin/arm-apple-darwin11-ld" ]; then
  step "Linker (this takes a while)"
  cd "$TC/src/libdispatch"; cmake -G Ninja -S . -B b -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$TC" -DCMAKE_INSTALL_LIBDIR=lib -DBUILD_TESTING=OFF >/dev/null; ninja -C b install >/dev/null
  cd "$TC/src/libtapi"; CC=clang CXX=clang++ INSTALLPREFIX="$TC" JOBS=$JOBS ./build.sh >build.log 2>&1 || { tail -20 build.log; exit 1; }; ./install.sh >>build.log 2>&1
  cd "$TC/src/cctools/cctools"; export LD_LIBRARY_PATH="$TC/lib"
  ./configure --prefix="$TC" --target=arm-apple-darwin11 --with-libtapi="$TC" --with-libdispatch="$TC" --with-libblocksruntime="$TC" CC=clang CXX=clang++ LDFLAGS="-Wl,-rpath,$TC/lib" >configure.out 2>&1 || { tail -20 configure.out; exit 1; }
  make -j"$JOBS" >make.out 2>&1 || { grep -m5 "error" make.out; exit 1; }; make install >>make.out 2>&1
fi
[ -x "$TC/bin/ldid" ] || { step "Signing tool"; make -C "$TC/src/ldid" >/dev/null 2>&1; cp "$TC/src/ldid/ldid" "$TC/bin/"; }

if [ ! -d "$SDK" ]; then
  step "SDK stubs"
  cp -r "$TC/src/sdks/iPhoneOS9.3.sdk" "$SDK.new"; python3 "$ROOT/tools/fix_sdk.py" "$SDK.new"; mv "$SDK.new" "$SDK"
fi
cat > "$TC/bin/ioscc" <<W
#!/bin/bash
# clang for armv7 iOS 9, linking with Apple's classic linker
export LD_LIBRARY_PATH="$TC/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
exec clang -target armv7-apple-ios9.0 -isysroot "$SDK" -fuse-ld="$TC/bin/arm-apple-darwin11-ld" -Wno-unused-command-line-argument "\$@"
W
chmod +x "$TC/bin/ioscc"; CC=$TC/bin/ioscc
# compile <flags> <library> <files...>
compile(){ local f="$1" l="$2" o; shift 2; o="$TC/obj/$(basename "$l" .a)"; mkdir -p "$o"; printf '%s\n' "$@" | xargs -P"$JOBS" -I{} sh -c "$CC $f -c {} -o $o/\$(basename {} .c).o"; $AR rcs "$l" "$o"/*.o; }

if [ ! -f "$IOS/lib/libz.a" ]; then step "zlib"; cd "$TC/src/zlib"; compile "-O2 -I. -w -DHAVE_UNISTD_H" "$IOS/lib/libz.a" *.c; cp zlib.h zconf.h "$IOS/include/"; fi
if [ ! -f "$IOS/lib/libmbedcrypto.a" ]; then
  step "mbedTLS"; cd "$TC/src/mbedtls"
  for o in "set MBEDTLS_THREADING_C" "set MBEDTLS_THREADING_PTHREAD" "set MBEDTLS_PLATFORM_MS_TIME_ALT" "unset MBEDTLS_NET_C" "unset MBEDTLS_SELF_TEST" "unset MBEDTLS_TIMING_C"; do python3 scripts/config.py $o; done
  cp "$ROOT/tools/ms_time_ios.c" library/
  compile "-O2 -Iinclude -Ilibrary -Iframework/include -ffunction-sections -fdata-sections -w" "$IOS/lib/libmbedtls.a" library/*.c
  cp -r include/* "$IOS/include/"; cp "$IOS/lib/libmbedtls.a" "$IOS/lib/libmbedx509.a"; cp "$IOS/lib/libmbedtls.a" "$IOS/lib/libmbedcrypto.a"
fi
if [ ! -f "$IOS/lib/libwebpdec.a" ]; then
  step "WebP"; cd "$TC/src/libwebp"
  compile "-O2 -I. -w -mfpu=neon" "$IOS/lib/libwebpdec.a" $(ls src/dec/*.c src/utils/*.c src/dsp/*.c | grep -vE "enc|sse|mips|avx|msa|_wasm"); mkdir -p "$IOS/include/webp"; cp src/webp/*.h "$IOS/include/webp/"
fi
if [ ! -f "$IOS/lib/libcurl.a" ]; then
  step "curl"; cd "$TC/src/curl"; [ -f configure ] || autoreconf -fi >autoreconf.out 2>&1; mkdir -p b-ios; cd b-ios
  ../configure --host=arm-apple-darwin --prefix="$IOS" CC="$CC" AR="$AR" RANLIB="$RANLIB" NM="$LLVM/llvm-nm" STRIP="$LLVM/llvm-strip" CFLAGS="-O2 -w" LDFLAGS="-framework CoreFoundation" --with-mbedtls="$IOS" --with-zlib="$IOS" $(cat "$ROOT/tools/curl-options.txt") >configure.out 2>&1 || { tail -20 configure.out; exit 1; }
  make -C lib -j"$JOBS" install >make.out 2>&1 || { grep -m5 "error" make.out; exit 1; }; make -C include install >>make.out 2>&1
fi
step "Ready. Now run ./build.sh"
