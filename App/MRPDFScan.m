#import "MRPDFScan.h"
#include <math.h>
#define DEPTH 32
typedef struct { CGAffineTransform m; bool clipped; long textMode; } State;
typedef struct { State s[DEPTH]; int top; bool broken, covered, hasRect; CGRect rect, box; CGPDFStreamRef image; } Scan;
static bool pops(CGPDFScannerRef s,CGPDFReal *v,int n){ for(int i=n-1;i>=0;i--) if(!CGPDFScannerPopNumber(s,&v[i])) return false; return true; }
static bool fills(CGRect r,CGRect box,double slack){       // r covers box, allowing a sliver at the edges
    double dx=box.size.width*slack,dy=box.size.height*slack;
    return r.origin.x<=box.origin.x+dx&&r.origin.y<=box.origin.y+dy&&r.origin.x+r.size.width>=box.origin.x+box.size.width-dx&&r.origin.y+r.size.height>=box.origin.y+box.size.height-dy;
}
static bool straight(CGAffineTransform m){ double k=fabs(m.a)+fabs(m.d); return m.a>0&&m.d>0&&fabs(m.b)<k*1e-3&&fabs(m.c)<k*1e-3; }
static void op_q(CGPDFScannerRef s,void *u){ Scan *c=u; if(c->top+1>=DEPTH){ c->broken=true; return; } c->s[c->top+1]=c->s[c->top]; c->top++; }
static void op_Q(CGPDFScannerRef s,void *u){ Scan *c=u; if(c->top>0) c->top--; }
static void op_cm(CGPDFScannerRef s,void *u){ Scan *c=u; CGPDFReal v[6]; if(!pops(s,v,6)){ c->broken=true; return; } c->s[c->top].m=CGAffineTransformConcat(CGAffineTransformMake(v[0],v[1],v[2],v[3],v[4],v[5]),c->s[c->top].m); }
static void op_re(CGPDFScannerRef s,void *u){ Scan *c=u; CGPDFReal v[4]; if(!pops(s,v,4)){ c->broken=true; return; } CGAffineTransform m=c->s[c->top].m; c->hasRect=straight(m); if(c->hasRect){ double x=v[0]*m.a+m.tx,y=v[1]*m.d+m.ty,w=v[2]*m.a,h=v[3]*m.d; if(w<0){ x+=w; w=-w; } if(h<0){ y+=h; h=-h; } c->rect=CGRectMake(x,y,w,h); } }
static void op_path(CGPDFScannerRef s,void *u){ ((Scan *)u)->hasRect=false; }
static void op_clip(CGPDFScannerRef s,void *u){ Scan *c=u; if(!c->hasRect||!fills(c->rect,c->box,0.02)) c->s[c->top].clipped=true; }
static void op_paint(CGPDFScannerRef s,void *u){ ((Scan *)u)->covered=false; }       // something is drawn over the image, or before it (then the image covers it)
static void op_Tr(CGPDFScannerRef s,void *u){ Scan *c=u; CGPDFInteger v; if(CGPDFScannerPopInteger(s,&v)) c->s[c->top].textMode=v; else c->broken=true; }
static void op_text(CGPDFScannerRef s,void *u){ Scan *c=u; if(c->s[c->top].textMode!=3) c->covered=false; }   // mode 3 is the invisible text of a scan
static void op_gs(CGPDFScannerRef s,void *u){      // see-through settings change how the image looks
    Scan *c=u; const char *n; CGPDFObjectRef o; CGPDFDictionaryRef d; if(!CGPDFScannerPopName(s,&n)){ c->broken=true; return; }
    o=CGPDFContentStreamGetResource(CGPDFScannerGetContentStream(s),"ExtGState",n); if(!o||!CGPDFObjectGetValue(o,kCGPDFObjectTypeDictionary,&d)) return;
    CGPDFReal a; if(CGPDFDictionaryGetNumber(d,"ca",&a)&&a<0.999) c->broken=true; CGPDFDictionaryRef m; if(CGPDFDictionaryGetDictionary(d,"SMask",&m)) c->broken=true;
    const char *bm; if(CGPDFDictionaryGetName(d,"BM",&bm)&&strcmp(bm,"Normal")&&strcmp(bm,"Compatible")) c->broken=true;
}
static void op_Do(CGPDFScannerRef s,void *u){
    Scan *c=u; const char *n,*t; CGPDFStreamRef st; if(!CGPDFScannerPopName(s,&n)){ c->broken=true; return; }
    CGPDFObjectRef o=CGPDFContentStreamGetResource(CGPDFScannerGetContentStream(s),"XObject",n); c->covered=false;
    if(!o||!CGPDFObjectGetValue(o,kCGPDFObjectTypeStream,&st)||!CGPDFDictionaryGetName(CGPDFStreamGetDictionary(st),"Subtype",&t)||strcmp(t,"Image")) return;
    CGAffineTransform m=c->s[c->top].m; if(c->s[c->top].clipped||!straight(m)) return; CGRect r=CGRectMake(m.tx,m.ty,m.a,m.d);
    // The image must match the page, not just cover it: a larger one would show parts that belong outside.
    if(!fills(r,c->box,0.02)||r.size.width>c->box.size.width*1.03||r.size.height>c->box.size.height*1.03) return;
    c->image=st; c->covered=true;
}
static int jpegInfo(const uint8_t *b,size_t n,int *w,int *h){      // number of colour channels, 0 if unreadable
    if(n<4||b[0]!=0xFF||b[1]!=0xD8) return 0; size_t i=2;
    while(i+9<n){ if(b[i]!=0xFF){ i++; continue; } uint8_t k=b[i+1]; if(k==0xFF){ i++; continue; } if(k==0xD8||k==1||(k>=0xD0&&k<=0xD7)){ i+=2; continue; } if(k==0xDA||k==0xD9) return 0;
        size_t l=(size_t)b[i+2]<<8|b[i+3]; if(k>=0xC0&&k<=0xCF&&k!=0xC4&&k!=0xC8&&k!=0xCC){ *h=b[i+5]<<8|b[i+6]; *w=b[i+7]<<8|b[i+8]; return b[i+9]; } if(l<2) return 0; i+=2+l; }
    return 0;
}
static bool plainColour(CGPDFDictionaryRef d){
    const char *n=NULL; CGPDFArrayRef a; if(!CGPDFDictionaryGetName(d,"ColorSpace",&n)&&(!CGPDFDictionaryGetArray(d,"ColorSpace",&a)||!CGPDFArrayGetName(a,0,&n))) return false;
    return !strcmp(n,"DeviceRGB")||!strcmp(n,"DeviceGray")||!strcmp(n,"ICCBased")||!strcmp(n,"CalRGB")||!strcmp(n,"CalGray");
}
NSData *MRPDFPageJPEG(CGPDFPageRef page,CGRect box){
    if(!page||CGPDFPageGetRotationAngle(page)%360!=0||box.size.width<=0||box.size.height<=0) return nil;
    CGPDFOperatorTableRef t=CGPDFOperatorTableCreate(); if(!t) return nil;
    struct { const char *n; CGPDFOperatorCallback f; } ops[]={{"q",op_q},{"Q",op_Q},{"cm",op_cm},{"re",op_re},{"m",op_path},{"l",op_path},{"c",op_path},{"v",op_path},{"y",op_path},{"W",op_clip},{"W*",op_clip},{"Do",op_Do},{"gs",op_gs},{"Tr",op_Tr},
        {"Tj",op_text},{"TJ",op_text},{"'",op_text},{"\"",op_text},{"f",op_paint},{"F",op_paint},{"f*",op_paint},{"B",op_paint},{"B*",op_paint},{"b",op_paint},{"b*",op_paint},{"S",op_paint},{"s",op_paint},{"sh",op_paint},{"BI",op_paint},{"EI",op_paint}};
    for(size_t i=0;i<sizeof ops/sizeof *ops;i++) CGPDFOperatorTableSetCallback(t,ops[i].n,ops[i].f);
    Scan c; memset(&c,0,sizeof c); c.s[0].m=CGAffineTransformIdentity; c.box=box;
    CGPDFContentStreamRef cs=CGPDFContentStreamCreateWithPage(page); CGPDFScannerRef s=cs?CGPDFScannerCreate(cs,t,&c):NULL; bool ok=s&&CGPDFScannerScan(s); NSData *out=nil;
    if(ok&&!c.broken&&c.covered&&c.image){
        CGPDFDictionaryRef d=CGPDFStreamGetDictionary(c.image); CGPDFObjectRef x; CGPDFDictionaryRef dp; CGPDFInteger ct;
        bool odd=CGPDFDictionaryGetObject(d,"SMask",&x)||CGPDFDictionaryGetObject(d,"Mask",&x)||CGPDFDictionaryGetObject(d,"Decode",&x)||(CGPDFDictionaryGetDictionary(d,"DecodeParms",&dp)&&CGPDFDictionaryGetInteger(dp,"ColorTransform",&ct));
        if(!odd&&plainColour(d)){
            CGPDFDataFormat f=CGPDFDataFormatRaw; NSData *j=CFBridgingRelease(CGPDFStreamCopyData(c.image,&f)); int w=0,h=0,n=f==CGPDFDataFormatJPEGEncoded?jpegInfo(j.bytes,j.length,&w,&h):0;
            if((n==1||n==3)&&w>0&&h>0&&fabs(((double)w/h)/(box.size.width/box.size.height)-1)<0.03) out=j;
        }
    }
    if(s) CGPDFScannerRelease(s); if(cs) CGPDFContentStreamRelease(cs); CGPDFOperatorTableRelease(t); return out;
}
