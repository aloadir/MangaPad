#!/bin/bash
# Prepares the Linux tests: an Objective-C runtime and Foundation (GNUstep), plus curl and mbedTLS for this computer.
# Run tools/setup.sh first. Extra packages:  sudo apt install lld libffi-dev libicu-dev libxml2-dev libxslt1-dev \
#     libgnutls28-dev robin-map-dev zlib1g-dev libqpdf-dev openssl curl zip
#     pip install pillow reportlab img2pdf pikepdf playwright && playwright install chromium
set -euo pipefail
. "$(dirname "$0")/common.sh"
[ -n "$LLD_BIN" ] && [ -x "$LLD_BIN" ] || { echo "Missing ld.lld. Install the test prerequisites with: sudo apt install lld"; exit 1; }
G=$TC/gnustep; H=$TC/host; export CC=clang CXX=clang++ LD_LIBRARY_PATH="$G/lib:$TC/lib"; mkdir -p "$G" "$H/lib" "$H/include"
get gsmake   https://github.com/gnustep/tools-make 7e585f8e45e4aeb2eeca8d9c362fb04f18df25ec
get libobjc2 https://github.com/gnustep/libobjc2   82affec66250e86bb204b41e1bf9a6a6aecbf022
git -C "$TC/src/libobjc2" submodule update -q --init --depth 1
get gsbase   https://github.com/gnustep/libs-base  171ccc2cf52e352a29481e6eb61382e8ede2c2f4
if [ ! -f "$G/lib/libgnustep-base.so" ]; then
  step "Objective-C runtime and Foundation (this takes a while)"
  mk(){ cd "$TC/src/gsmake"; ./configure --prefix="$G" --with-layout=fhs --with-library-combo=ng-gnu-gnu --with-runtime-abi=gnustep-2.0 >configure.out 2>&1; make install >>configure.out 2>&1; }
  mk; cd "$TC/src/libobjc2"
  cmake -G Ninja -S . -B b -DCMAKE_BUILD_TYPE=Release -DTESTS=OFF -DCMAKE_ASM_COMPILER=clang -DCMAKE_INSTALL_PREFIX="$G" -DGNUSTEP_INSTALL_TYPE=NONE -DEMBEDDED_BLOCKS_RUNTIME=ON >/dev/null; ninja -C b install >/dev/null
  export PKG_CONFIG_PATH="$G/lib/pkgconfig" CPPFLAGS="-I$G/include" LDFLAGS="-L$G/lib -fuse-ld=$LLD_BIN"
  mk; set +u; . "$G/share/GNUstep/Makefiles/GNUstep.sh"; set -u
  cd "$TC/src/gsbase"; { ./configure --disable-tls --disable-libcurl --disable-nsurlsession && make -j"$JOBS" && make install; } >build.out 2>&1 || { tail -20 build.out; exit 1; }
  unset CPPFLAGS LDFLAGS PKG_CONFIG_PATH
fi
if [ ! -f "$H/lib/libcurl.a" ]; then
  step "curl and mbedTLS for this computer"
  mkdir -p "$TC/src/mbedtls-host"; cp -r "$TC/src/mbedtls/." "$TC/src/mbedtls-host/"; cd "$TC/src/mbedtls-host"; rm -f library/ms_time_ios.c; python3 scripts/config.py unset MBEDTLS_PLATFORM_MS_TIME_ALT
  mkdir -p obj; ls library/*.c | xargs -P"$JOBS" -I{} sh -c 'clang -O2 -fPIC -w -Iinclude -Ilibrary -Iframework/include -c {} -o obj/$(basename {} .c).o'
  for l in mbedtls mbedx509 mbedcrypto; do ar rcs "$H/lib/lib$l.a" obj/*.o; done; cp -r include/* "$H/include/"
  mkdir -p "$TC/src/curl/b-host"; cd "$TC/src/curl/b-host"; ../configure --prefix="$H" CFLAGS="-O2 -w -fPIC" --with-mbedtls="$H" --with-zlib $(cat "$ROOT/tools/curl-options.txt") >configure.out 2>&1 || { tail -20 configure.out; exit 1; }
  make -C lib -j"$JOBS" install >make.out 2>&1; make -C include install >>make.out 2>&1
fi
step "Ready. Now run Tests/run_all.sh"
