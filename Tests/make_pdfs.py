import img2pdf,io,os,pikepdf
from PIL import Image
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
o='/tmp/mangapad-tests/pdf'; os.makedirs(o,exist_ok=True); [os.remove(f'{o}/{f}') for f in os.listdir(o)]
W,H=600,900; g=Image.effect_noise((1200,1800),40)
def j(mode='RGB',size=None,**k):
    b=io.BytesIO(); (g.resize(size) if size else g).convert(mode).save(b,'JPEG',**k); b.seek(0); return b
open('/tmp/mangapad-tests/a.jpg','wb').write(j().read()); open('/tmp/mangapad-tests/g.jpg','wb').write(j('L').read()); open('/tmp/mangapad-tests/c.jpg','wb').write(j('CMYK').read()); g.save('/tmp/mangapad-tests/a.png'); Image.merge('RGBA',[g]*4).save('/tmp/mangapad-tests/al.png')
for n,f in (('yes-img2pdf','a.jpg'),('yes-gray','g.jpg'),('no-cmyk','c.jpg'),('no-png','a.png')): open(f'{o}/{n}.pdf','wb').write(img2pdf.convert('/tmp/mangapad-tests/'+f))
def rl(name,fn):
    c=canvas.Canvas(f'{o}/{name}.pdf',pagesize=(W,H),pageCompression=0); fn(c); c.save()
full=lambda c:c.drawImage('/tmp/mangapad-tests/a.jpg',0,0,W,H)
def text(c,mode=0): t=c.beginText(50,500); t.setTextRenderMode(mode); t.setFont('Helvetica',30); t.textLine('Hello'); c.drawText(t)
rl('yes-plain',full); rl('yes-ocr-text',lambda c:(full(c),text(c,3))); rl('no-text-on-top',lambda c:(full(c),text(c))); rl('no-text-only',text)
rl('yes-white-first',lambda c:(c.setFillColorRGB(1,1,1),c.rect(0,0,W,H,stroke=0,fill=1),full(c))); rl('no-half-page',lambda c:c.drawImage('/tmp/mangapad-tests/a.jpg',0,0,W/2,H/2)); rl('no-margin',lambda c:c.drawImage('/tmp/mangapad-tests/a.jpg',30,45,W-60,H-90))
rl('no-line-on-top',lambda c:(full(c),c.line(0,0,300,300))); rl('no-see-through-png',lambda c:c.drawImage('/tmp/mangapad-tests/al.png',0,0,W,H,mask='auto')); rl('no-small-image-on-top',lambda c:(full(c),c.drawImage('/tmp/mangapad-tests/g.jpg',10,10,60,90))); rl('yes-two-full',lambda c:(c.drawImage('/tmp/mangapad-tests/g.jpg',0,0,W,H),full(c)))
rl('no-alpha',lambda c:(c.setFillAlpha(.5),full(c))); rl('no-bleed',lambda c:c.drawImage('/tmp/mangapad-tests/a.jpg',-60,-90,W+120,H+180))
def ed(src,name,fn):
    p=pikepdf.open(f'{o}/{src}.pdf'); fn(p,p.pages[0]); p.save(f'{o}/{name}.pdf')
def raw(p,b): 
    pg=p.pages[0]; n=list(pg.images.keys())[0]; pg.Contents=p.make_stream(b.replace(b'IM',n.encode()))
ed('yes-plain','no-rotated',lambda p,g_:g_.__setattr__('Rotate',90)); ed('yes-plain','no-small-clip',lambda p,_:raw(p,b'q 100 100 200 200 re W n 600 0 0 900 0 0 cm IM Do Q')); ed('yes-plain','yes-full-clip',lambda p,_:raw(p,b'q 0 0 600 900 re W n 600 0 0 900 0 0 cm IM Do Q')); ed('yes-plain','no-upside-down',lambda p,_:raw(p,b'q 600 0 0 -900 0 900 cm IM Do Q')); ed('yes-plain','yes-flip-twice',lambda p,_:raw(p,b'q 1 0 0 -1 0 900 cm q 600 0 0 -900 0 900 cm IM Do Q Q'))
ed('yes-plain','no-junk',lambda p,_:raw(p,b'q cm IM Do /X (bad << >> Q')); ed('yes-plain','no-shape-path-clip',lambda p,_:raw(p,b'q 0 0 m 600 0 l 300 900 l h W n 600 0 0 900 0 0 cm IM Do Q')); ed('yes-plain','no-deep',lambda p,_:raw(p,b'q '*60+b'600 0 0 900 0 0 cm IM Do'+b' Q'*60)); ed('yes-plain','no-empty',lambda p,_:raw(p,b''))
def dec(p,pg): list(pg.images.values())[0].Decode=pikepdf.Array([1,0,1,0,1,0])
ed('yes-plain','no-inverted',dec)
def crop(p,pg): pg.CropBox=pikepdf.Array([100,100,500,800])
ed('yes-plain','no-cropped',crop); ed('yes-plain','no-stretched',lambda p,pg:(pg.__setattr__('MediaBox',pikepdf.Array([0,0,900,900])),raw(p,b'q 900 0 0 900 0 0 cm IM Do Q')))
