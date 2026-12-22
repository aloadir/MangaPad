#!/bin/bash
# Core: MangaDex client, downloads, update checks, CBZ, storage, groups. Uses a stand-in for MangaDex, never the real site.
. "$(dirname "$0")/env.sh"
$OBJC -DMR_TEST test.m ../App/{MRCore,MRStore,MRHTTP,MRMangaDex,MRProvider,MRDownloader,MRGroups}.m ../App/MRZip.c -o bin/core $H/lib/libcurl.a $H/lib/libmbedtls.a $LIBS || exit 1
python3 mock.py 2>$T/mock.err & M=$!; trap "kill $M" EXIT; sleep 1.5
MANGAPAD_BASE=$(mktemp -d) timeout 150 bin/core
