#!/bin/bash
# Upload server: first direct requests, including hostile ones, then the page in a real browser.
. "$(dirname "$0")/env.sh"
$OBJC srv.m ../App/{MRServer,MRCore,MRStore}.m ../App/MRZip.c -o bin/srv $LIBS || exit 1
bash srv_test.sh || exit 1
U="$T/up/Minha Série"; mkdir -p "$U/Vol 1"; cp "data/lib/Série Ação/Cap 2.cbz" "$U/Vol 1/"; cp data/lib/z64.cbz "$U/Vol 1/Cap 10.cbz"; cp data/lib/truncated.cbz "$U/Quebrado.cbz"; echo x >"$U/livro.cbr"; echo x >"$U/ComicInfo.xml"
MANGAPAD_BASE=$(mktemp -d) bin/srv pt >$T/srv.log 2>&1 & S=$!; for i in $(seq 100); do grep -q "^up" $T/srv.log && break; sleep .3; done
timeout 100 python3 page_test.py; r=$?; kill $S 2>/dev/null; exit $r
