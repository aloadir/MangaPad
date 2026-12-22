# Called by run_server.sh
. "$(dirname "$0")/env.sh"; export MANGAPAD_BASE=$(mktemp -d)
bin/srv > $T/srv1.log 2>&1 & S=$!; for i in 1 2 3 4 5 6 7 8 9 10; do grep -q "^up" $T/srv1.log && break; sleep .3; done; head -2 $T/srv1.log
M=$MANGAPAD_BASE/MangaPad/Manga; B=http://127.0.0.1:8080; bad=0; HH="X-MangaPad: 1"
t(){ if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted [$2] got [$3]"; bad=$((bad+1)); fi; }
post(){ curl -s -o /tmp/o -w '%{http_code}' -H "$HH" -X POST "$@"; }
C="data/lib/Série Ação/Cap 2.cbz"
t "page opens" 200 $(curl -s -o /tmp/pg -w '%{http_code}' $B/); t "page language filled in" 1 $(grep -c '<html lang="en">' /tmp/pg)
t "upload with accents and spaces" 200 $(post --data-binary @"$C" "$B/api/upload?path=S%C3%A9rie%20A%C3%A7%C3%A3o&name=Cap%20%232%20%26%20mais%2B.cbz"); cmp "$C" "$M/Série Ação/Cap #2 & mais+.cbz" && echo "ok   identical file"
t "same name again" 409 $(post --data-binary @"$C" "$B/api/upload?path=S%C3%A9rie%20A%C3%A7%C3%A3o&name=Cap%20%232%20%26%20mais%2B.cbz")
t "keep both" 200 $(post --data-binary @"$C" "$B/api/upload?path=S%C3%A9rie%20A%C3%A7%C3%A3o&name=Cap%20%232%20%26%20mais%2B.cbz&mode=keep"); t "two files now" 2 $(ls "$M/Série Ação" | wc -l)
t "replace" 200 $(post --data-binary @data/lib/z64.cbz "$B/api/upload?path=S%C3%A9rie%20A%C3%A7%C3%A3o&name=Cap%20%232%20%26%20mais%2B.cbz&mode=replace"); cmp data/lib/z64.cbz "$M/Série Ação/Cap #2 & mais+.cbz" && echo "ok   replaced"
t "broken cbz refused" 422 $(post --data-binary @data/lib/truncated.cbz "$B/api/upload?path=&name=x.cbz"); t "other file type refused" 415 $(post --data-binary @run_all.sh "$B/api/upload?path=&name=run.sh"); t "empty refused" 400 $(post "$B/api/upload?path=&name=e.cbz" -H "Content-Length: 0")
printf '%%PDF-1.4\nx' > /tmp/mangapad-tests/ok.pdf; echo nope > /tmp/mangapad-tests/bad.pdf
t "PDF accepted" 200 $(post --data-binary @/tmp/mangapad-tests/ok.pdf "$B/api/upload?path=&name=Livro.PDF"); t "fake PDF refused" 422 $(post --data-binary @/tmp/mangapad-tests/bad.pdf "$B/api/upload?path=&name=b.pdf"); t "image accepted" 200 $(post --data-binary @"data/lib/Imagens soltas/1.jpg" "$B/api/upload?path=&name=foto.jpeg"); t "PDF rename keeps .PDF" 200 $(post "$B/api/rename?path=Livro.PDF&name=Outro"); t "renamed" 1 $(ls "$M" | grep -c '^Outro.PDF$'); rm -f "$M"/Outro.PDF "$M"/foto.jpeg
t "too big for the iPad" 507 $(post "$B/api/check?path=&name=e.cbz&size=99999999999999999")
for p in "../x" "a/../../x" "%2e%2e/x" "..%2fx" ".cache" "/etc" "a/%00b"; do r=$(curl -s -o /tmp/o -w '%{http_code}' -H "$HH" "$B/api/list?path=$p"); case $r in 403|404) echo "ok   outside path $p -> $r";; *) echo "FAIL $p $r"; bad=$((bad+1));; esac; done
ln -s /etc "$M/link"; t "link to outside blocked" 403 $(curl -s -o /tmp/o -w '%{http_code}' -H "$HH" "$B/api/list?path=link"); t "write through link blocked" 403 $(post --data-binary @"$C" "$B/api/upload?path=link&name=a.cbz"); rm "$M/link"
t "name with slashes stays inside" 200 $(post "$B/api/mkdir?path=&name=a%2F..%2Fb"); ls "$M"
t "another website's request refused" 403 $(curl -s -o /tmp/o -w '%{http_code}' -X POST "$B/api/delete?path=S%C3%A9rie%20A%C3%A7%C3%A3o"); t "disguised host refused" 403 $(curl -s -o /tmp/o -w '%{http_code}' -H "$HH" -H "Host: evil.example" "$B/api/list?path="); t "no cross-site permission" 0 $(curl -s -i -X OPTIONS $B/api/delete | grep -ic access-control)
t "deleting the whole Manga folder refused" 404 $(post "$B/api/delete?path=")
mkdir -p "$M/Serie" "$M/Serie 2"; cp "$C" "$M/Serie/a.cbz"; t "rename folder" 200 $(post "$B/api/rename?path=Serie&name=Nova"); sleep .8
python3 - "$MANGAPAD_BASE" <<'P'
import json,sys; s=json.load(open(sys.argv[1]+'/MangaPad/state.json')); k=list(s['progress']); l=s['library'][0]
print('ok   ' if any(x.endswith('/Nova/a.cbz') for x in k) and any(x.endswith('/Serie 2/a.cbz') for x in k) and l['title']=='Nova' and l['key'].endswith('/Nova') else 'FAIL ','reading progress and library follow the rename')
P
t "rename keeps .cbz" 200 $(post "$B/api/rename?path=Nova/a.cbz&name=Capitulo"); t "file there" "Capitulo.cbz" "$(ls "$M/Nova")"; t "rename onto existing" 409 $(post "$B/api/rename?path=Nova&name=Serie%202")
t "delete" 200 $(post "$B/api/delete?path=Nova"); sleep .8; t "library entry gone" 0 $(python3 -c "import json;print(len(json.load(open('$MANGAPAD_BASE/MangaPad/state.json'))['library']))"); t "delete twice" 404 $(post "$B/api/delete?path=Nova")
L=$(python3 -c "print('n'*300+'.cbz')"); t "very long name" 200 $(post --data-binary @"$C" "$B/api/upload?path=&name=$L"); ls "$M" | grep -q '^nnn.*\.cbz$' && echo "ok   long name still .cbz"
# interrupted upload leaves nothing behind
python3 - <<'P'
import socket; s=socket.create_connection(('127.0.0.1',8080)); s.sendall(b'POST /api/upload?path=&name=cut.cbz HTTP/1.1\r\nHost: 127.0.0.1\r\nX-MangaPad: 1\r\nContent-Length: 5000000\r\n\r\n'+b'x'*300000); s.close()
for junk in (b'\x00\xff\r\n\r\n',b'GET\r\n\r\n',b'GET / HTTP/1.1\r\n'+b'A'*20000,b'POST /api/upload?path=&name=%ZZ.cbz HTTP/1.1\r\nHost: 1.1.1.1\r\nContent-Length: -5\r\nX-MangaPad: 1\r\n\r\n'):
    c=socket.create_connection(('127.0.0.1',8080)); c.sendall(junk); c.shutdown(socket.SHUT_WR); c.recv(500); c.close()
P
sleep .8; t "interrupted upload cleaned up" 0 $(ls -A $MANGAPAD_BASE/MangaPad | grep -c upload-); t "no partial file" 0 $(ls "$M" | grep -c cut)
# 300 MB upload: speed and memory
python3 - <<'P'
import zipfile,os
with zipfile.ZipFile('/tmp/mangapad-tests/big.cbz','w') as z:
    b=os.urandom(10_000_000)
    for i in range(30): z.writestr(f'{i}.jpg',b)
P
t "300 MB file" 200 $(post --data-binary @/tmp/mangapad-tests/big.cbz "$B/api/upload?path=&name=big.cbz"); cmp /tmp/mangapad-tests/big.cbz $M/big.cbz && echo "ok   identical"; grep VmHWM /proc/$S/status
for i in $(seq 30); do curl -s -H "$HH" "$B/api/list?path=" -o /dev/null & done; wait $(jobs -p | grep -v $S); t "alive after 30 at once" 200 $(curl -s -o /tmp/o -w '%{http_code}' $B/)
kill $S; wait $S 2>/dev/null; echo "problems: $bad"; [ $bad = 0 ]
