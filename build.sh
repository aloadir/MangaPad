#!/bin/bash
# Builds MangaPad.app for armv7 / iOS 9 and packs the .deb into out/. Run tools/setup.sh once before.
set -eo pipefail
. "$(dirname "$0")/tools/common.sh"; R=$ROOT; CC=$TC/bin/ioscc; I=$TC/ios
[ -x "$CC" ] || { echo "Run tools/setup.sh first."; exit 1; }
VER=$(grep -oE 'MR_VERSION @"[0-9.]+' $R/App/MRCore.h | grep -oE '[0-9.]+$'); O=$R/obj; mkdir -p $O
F="-O2 -g0 -I$I/include -Wall -Wno-objc-protocol-method-implementation -Wno-incomplete-implementation -Wno-deprecated-declarations"
for f in $R/App/*.m $R/App/*.c $R/Res/compat.c; do b=$(basename $f); X=""; [[ $f == *.m ]] && X="-fobjc-arc -fobjc-exceptions"; echo "$CC $F $X -c $f -o $O/$b.o"; done | xargs -P"$JOBS" -I{} sh -c "{}"
A=$R/out/MangaPad.app; mkdir -p $A
$CC -Wl,-dead_strip -Wl,-sdk_version,9.3 -o $A/MangaPad $O/*.o $I/lib/libcurl.a $I/lib/libmbedtls.a $I/lib/libz.a $I/lib/libwebpdec.a -fobjc-arc -framework UIKit -framework Foundation -framework CFNetwork -framework CoreGraphics -framework QuartzCore -framework ImageIO -framework CoreFoundation -framework SystemConfiguration
$LLVM/llvm-strip -x $A/MangaPad 2>/dev/null || true
sed "s/@VER@/$VER/g" $R/Res/Info.plist > $A/Info.plist; cp $R/Res/*.png $A/; cp $R/Res/cacert.pem $A/
printf 'APPL????' > $A/PkgInfo
$TC/bin/ldid -Iio.github.mangapad -S$R/Res/ent.plist $A/MangaPad
cp $R/Res/Licenses.txt $R/Res/upload.html $A/
# ---- .deb (gzip only: the package tools on iOS 9 don't know newer formats)
D=$R/out/deb-$VER; mkdir -p $D/DEBIAN $D/Applications; cp -r $A $D/Applications/
cat > $D/DEBIAN/control <<C
Package: io.github.mangapad
Name: MangaPad
Version: $VER
Architecture: iphoneos-arm
Description: Manga reader for iPad on iOS 9: MangaDex, CBZ files, iCloud Drive and your PC
Maintainer: MangaPad <mangapad@localhost>
Author: MangaPad
Section: Multimedia
Depends: firmware (>= 9.0)
C
cat > $D/DEBIAN/postinst <<'C'
#!/bin/sh
for d in /var/mobile/Documents /var/mobile/Documents/MangaPad /var/mobile/Documents/MangaPad/Manga; do
  if [ ! -d "$d" ]; then mkdir "$d"; chown 501:501 "$d"; fi
done
chmod 755 /Applications/MangaPad.app/MangaPad
su mobile -c uicache 2>/dev/null || uicache 2>/dev/null || true
exit 0
C
cat > $D/DEBIAN/postrm <<'C'
#!/bin/sh
if [ "$1" = "remove" ]; then su mobile -c uicache 2>/dev/null || uicache 2>/dev/null || true; fi
exit 0
C
find $D -type d -exec chmod 755 {} +; find $D -type f -exec chmod 644 {} +; chmod 755 $D/DEBIAN/postinst $D/DEBIAN/postrm $D/Applications/MangaPad.app/MangaPad
dpkg-deb --root-owner-group --uniform-compression -Zgzip -b $D $R/out/MangaPad_${VER}_iphoneos-arm.deb
