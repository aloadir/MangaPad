import cairocffi as c, math, sys
out=sys.argv[1]
def rr(x,X,Y,W,H,r):
    x.new_sub_path(); x.arc(X+W-r,Y+r,r,-math.pi/2,0); x.arc(X+W-r,Y+H-r,r,0,math.pi/2); x.arc(X+r,Y+H-r,r,math.pi/2,math.pi); x.arc(X+r,Y+r,r,math.pi,1.5*math.pi); x.close_path()
def icon(n,name):
    s=c.ImageSurface(c.FORMAT_RGB24,n,n); x=c.Context(s); x.scale(n/76,n/76); x.set_source_rgb(.82,.27,.30); x.paint()
    # an open book made of two pages, each split into comic panels
    for side in (0,1):
        X=10 if side==0 else 39; x.set_source_rgb(1,.97,.93); rr(x,X,17,27,42,2.5); x.fill(); x.set_source_rgb(.16,.15,.22)
        P=[(3,3,21,14),(3,20,9.5,19),(14.5,20,9.5,19)] if side==0 else [(3,3,9.5,14),(14.5,3,9.5,14),(3,20,21,19)]
        for a,b,w,h in P: rr(x,X+a,17+b,w,h,1); x.fill()
    x.set_source_rgb(1,.80,.36); x.arc(52.5,47,6,0,7); x.fill()
    s.write_to_png(f'{out}/{name}.png')
for n,m in ((76,'Icon-76'),(152,'Icon-76@2x'),(40,'Icon-40'),(80,'Icon-40@2x'),(29,'Icon-29'),(58,'Icon-29@2x')): icon(n,m)
def tab(name,f):
    for k in (1,2):
        s=c.ImageSurface(c.FORMAT_ARGB32,28*k,28*k); x=c.Context(s); x.scale(k,k); x.set_line_width(1.8); x.set_line_cap(c.LINE_CAP_ROUND); x.set_line_join(c.LINE_JOIN_ROUND); f(x); s.write_to_png(f'{out}/tab-{name}'+('@2x' if k==2 else '')+'.png')
def lib(x):
    for X in (4,10.5): rr(x,X,4,5.5,20,1); x.stroke()
    x.save(); x.translate(18.5,4.6); x.rotate(-.22); rr(x,0,1,5,19.4,1); x.stroke(); x.restore()
def sea(x): x.arc(12,12,7.5,0,7); x.stroke(); x.move_to(17.6,17.6); x.line_to(24,24); x.stroke()
def fil(x): x.move_to(4,22.5); x.line_to(4,6); x.line_to(11,6); x.line_to(13.5,9); x.line_to(24,9); x.line_to(24,22.5); x.close_path(); x.stroke()
def upd(x):
    x.move_to(5,20); x.curve_to(8,17,7,14,7.5,11); x.curve_to(8.2,7,11,5,14,5); x.curve_to(17,5,19.8,7,20.5,11); x.curve_to(21,14,20,17,23,20); x.close_path(); x.stroke(); x.arc(14,21,2.8,0.25,math.pi-.25); x.stroke()
def sett(x):
    for y,k in ((7,18),(14,9),(21,16)):
        x.move_to(4,y); x.line_to(k-2.6,y); x.move_to(k+2.6,y); x.line_to(24,y); x.stroke(); x.arc(k,y,2.6,0,7); x.stroke()
for n,f in (('library',lib),('search',sea),('files',fil),('updates',upd),('settings',sett)): tab(n,f)
