# Stand-in for MangaDex: TLS 1.3 only, answers shaped like the published API docs, one deliberately failing image server.
import http.server, ssl, json, io, re, sys, threading
from urllib.parse import urlsplit, parse_qs
from PIL import Image, ImageDraw
log=[]; state={'flaky':0,'extra':False,'429':0}
def img(n,w=600,h=900,fmt='JPEG'):
    i=Image.new('RGB',(w,h),(250,250,250)); ImageDraw.Draw(i).text((50,50),f'page {n}',fill=0); b=io.BytesIO(); i.save(b,fmt); return b.getvalue()
def manga(i): return {"id":f"m{i}","type":"manga","attributes":{"title":{"ja-ro":"Teste Ação"} if i==2 else {"en":f"Series {i}"},"altTitles":[],"description":[] if i==3 else {"en":"Desc\n\n---\nlinks","pt-br":"Descrição"},"originalLanguage":"ja","status":"ongoing","tags":[{"id":"t","type":"tag","attributes":{"name":{"en":"Long Strip"}}}] if i==2 else [],"availableTranslatedLanguages":["en","pt-br",None]},"relationships":[{"id":"a","type":"author","attributes":{"name":"Autor"}},{"id":"c","type":"cover_art","attributes":{"fileName":"cov.png"}}] if i!=3 else [{"id":"a","type":"author"}]}
def ch(i,num,lang,group,pages=5,ext=None,date=None): return {"id":f"c{i}","type":"chapter","attributes":{"volume":None,"chapter":num,"title":"Título" if i%2 else None,"translatedLanguage":lang,"externalUrl":ext,"readableAt":date or f"2026-01-{i%28+1:02d}T00:00:00+00:00","pages":pages},"relationships":[{"id":"g","type":"scanlation_group","attributes":{"name":group}}] if group else []}
CH=[ch(1,"1","en","A"),ch(2,"1","pt-br","B"),ch(3,"2","en","A"),ch(4,"2","en","C"),ch(5,"10","pt-br","B"),ch(6,"9.5","en",None),ch(7,None,"en","A"),ch(8,"11","en","Pub",0,"https://pub.example/x"),ch(9,"12","en","A")]
class H(http.server.BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    def log_message(s,*a): pass
    def out(s,b,code=200,t='application/json',h={}):
        if not isinstance(b,bytes): b=json.dumps(b).encode()
        s.send_response(code); s.send_header('Content-Type',t); s.send_header('Content-Length',str(len(b)))
        for k,v in h.items(): s.send_header(k,v)
        s.end_headers(); s.wfile.write(b)
    def do_POST(s):
        b=json.loads(s.rfile.read(int(s.headers['Content-Length']))); log.append(('REPORT',b)); s.out({})
    def do_GET(s):
        u=urlsplit(s.path); q=parse_qs(u.query); host=s.headers['Host']; log.append((host,s.path,s.headers.get('User-Agent'),s.headers.get('Via')))
        if u.path=='/_log': return s.out(log)
        if u.path=='/_extra': state['extra']=True; return s.out({})
        if host=='api.mangadex.org':
            if u.path=='/manga': return s.out({"result":"ok","data":[manga(i) for i in (1,2,3)],"total":3}) if q.get('title')!=['x&y ç'] else s.out({"data":[manga(9)],"total":1})
            if u.path=='/manga/block/feed': s.send_response(302); s.send_header('Location','https://api.mangadex.org/edge/challenge'); s.send_header('Content-Length','0'); return s.end_headers()
            if u.path=='/manga/big/feed':
                o=int(q['offset'][0]); return s.out({"data":[ch(1000+i,str(i),'en','A') for i in range(o,min(o+500,1203))],"total":1203})
            if u.path=='/manga/junk/feed': return s.out(b'<html>nope',t='text/html')
            if u.path.endswith('/feed'):
                l=q.get('translatedLanguage[]',[]); d=[c for c in CH if c['attributes']['translatedLanguage'] in l]
                if state['extra']: d=[ch(50,"13","pt-br","B",date="2026-12-20T00:00:00+00:00"),ch(51,"14","fr","B",date="2026-12-21T00:00:00+00:00")]+d; d=[c for c in d if c['attributes']['translatedLanguage'] in l]
                return s.out({"data":d,"total":len(d)})
            if u.path.startswith('/at-home/server/'):
                c=u.path.split('/')[-1]
                if c=='c404': return s.out({"result":"error"},404)
                n=5; state['flaky']+=1; base='https://bad.mangadex.network/tok' if c=='c3' and state['flaky']<=1 or c=='c3bad' else 'https://good.mangadex.network/tok'
                return s.out({"result":"ok","baseUrl":base,"chapter":{"hash":"h"+c,"data":[f"{i}-x.png" for i in range(n)],"dataSaver":[f"{i}-x.jpg" for i in range(n)]}})
        if host=='bad.mangadex.network': return s.out(b'oops',502)
        if host=='good.mangadex.network' or host=='uploads.mangadex.org': return s.out(img(u.path),t='image/jpeg',h={'X-Cache':'HIT'})
        s.out({"e":1},404)
c=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.minimum_version=ssl.TLSVersion.TLSv1_3; c.load_cert_chain('data/srv.pem','data/srv.key')
class S(http.server.ThreadingHTTPServer): daemon_threads=True
s=S(('127.0.0.1',9443),H); s.socket=c.wrap_socket(s.socket,server_side=True); s.serve_forever()
