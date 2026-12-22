#include <qpdf/QPDF.hh>
#include <qpdf/QPDFPageDocumentHelper.hh>
#include <qpdf/QPDFPageObjectHelper.hh>
#include <qpdf/QPDFObjectHandle.hh>
#include <map>
#include <vector>
#include <string>
#include <cstring>
#include "CoreGraphics/CoreGraphics.h"
typedef QPDFObjectHandle O; struct Ob{O o;}; struct Pg{std::shared_ptr<QPDF> q; QPDFPageObjectHelper p;}; struct Tb{std::map<std::string,CGPDFOperatorCallback> m;}; struct Sc{Pg*p;Tb*t;void*u;std::vector<O> st;};
static Ob*mk(O o){return new Ob{o};} static const char*nm(O o){return strdup(o.getName().c_str()+1);}
struct CB:O::ParserCallbacks{Sc*s;void handleObject(O o)override{ if(o.isOperator()){auto i=s->t->m.find(o.getOperatorValue()); if(i!=s->t->m.end()) i->second(s,s->u); s->st.clear();} else if(!o.isInlineImage()) s->st.push_back(o);} void handleEOF()override{}};
extern "C"{
CGPDFPageRef fakePage(const char*f,double*b){ auto q=std::make_shared<QPDF>(); q->setSuppressWarnings(true); q->processFile(f); auto p=QPDFPageDocumentHelper(*q).getAllPages().at(0); auto r=p.getAttribute("/CropBox",false); if(!r.isArray()) r=p.getAttribute("/MediaBox",false); for(int i=0;i<4;i++) b[i]=r.getArrayItem(i).getNumericValue(); return new Pg{q,p}; }
int CGPDFPageGetRotationAngle(CGPDFPageRef p){auto r=p->p.getAttribute("/Rotate",false);return r.isInteger()?(int)r.getIntValue():0;} CGPDFOperatorTableRef CGPDFOperatorTableCreate(){return new Tb;} void CGPDFOperatorTableSetCallback(CGPDFOperatorTableRef t,const char*n,CGPDFOperatorCallback c){t->m[n]=c;} void CGPDFOperatorTableRelease(CGPDFOperatorTableRef t){delete t;}
CGPDFContentStreamRef CGPDFContentStreamCreateWithPage(CGPDFPageRef p){return p;} void CGPDFContentStreamRelease(CGPDFContentStreamRef){} CGPDFScannerRef CGPDFScannerCreate(CGPDFContentStreamRef c,CGPDFOperatorTableRef t,void*u){return new Sc{c,t,u,{}};} void CGPDFScannerRelease(CGPDFScannerRef s){delete s;} CGPDFContentStreamRef CGPDFScannerGetContentStream(CGPDFScannerRef s){return s->p;}
bool CGPDFScannerScan(CGPDFScannerRef s){try{CB c;c.s=s;s->p->p.parseContents(&c);return true;}catch(std::exception&){return false;}}
bool CGPDFScannerPopNumber(CGPDFScannerRef s,CGPDFReal*v){if(s->st.empty()||!s->st.back().isNumber())return false;*v=s->st.back().getNumericValue();s->st.pop_back();return true;} bool CGPDFScannerPopInteger(CGPDFScannerRef s,CGPDFInteger*v){if(s->st.empty()||!s->st.back().isInteger())return false;*v=s->st.back().getIntValue();s->st.pop_back();return true;} bool CGPDFScannerPopName(CGPDFScannerRef s,const char**v){if(s->st.empty()||!s->st.back().isName())return false;*v=nm(s->st.back());s->st.pop_back();return true;}
CGPDFObjectRef CGPDFContentStreamGetResource(CGPDFContentStreamRef p,const char*c,const char*n){auto r=p->p.getAttribute("/Resources",false);if(!r.isDictionary())return 0;auto d=r.getKey(std::string("/")+c);if(!d.isDictionary())return 0;auto x=d.getKey(std::string("/")+n);return x.isNull()?0:mk(x);}
bool CGPDFObjectGetValue(CGPDFObjectRef o,int t,void*v){if(t==kCGPDFObjectTypeStream?!o->o.isStream():!o->o.isDictionary())return false;*(Ob**)v=o;return true;} CGPDFDictionaryRef CGPDFStreamGetDictionary(CGPDFStreamRef s){return mk(s->o.getDict());}
#define K auto x=d->o.getKey(std::string("/")+k); if(x.isNull()) return false;
bool CGPDFDictionaryGetObject(CGPDFDictionaryRef d,const char*k,CGPDFObjectRef*v){K *v=mk(x);return true;} bool CGPDFDictionaryGetDictionary(CGPDFDictionaryRef d,const char*k,CGPDFDictionaryRef*v){K if(!x.isDictionary())return false;*v=mk(x);return true;} bool CGPDFDictionaryGetArray(CGPDFDictionaryRef d,const char*k,CGPDFArrayRef*v){K if(!x.isArray())return false;*v=mk(x);return true;} bool CGPDFDictionaryGetName(CGPDFDictionaryRef d,const char*k,const char**v){K if(!x.isName())return false;*v=nm(x);return true;} bool CGPDFDictionaryGetNumber(CGPDFDictionaryRef d,const char*k,CGPDFReal*v){K if(!x.isNumber())return false;*v=x.getNumericValue();return true;} bool CGPDFDictionaryGetInteger(CGPDFDictionaryRef d,const char*k,CGPDFInteger*v){K if(!x.isInteger())return false;*v=x.getIntValue();return true;} bool CGPDFArrayGetName(CGPDFArrayRef a,size_t i,const char**v){auto x=a->o.getArrayItem(i);if(!x.isName())return false;*v=nm(x);return true;}
const void*CGPDFStreamCopyData(CGPDFStreamRef s,CGPDFDataFormat*f){auto fl=s->o.getDict().getKey("/Filter"); if(fl.isArray()&&fl.getArrayNItems()==1) fl=fl.getArrayItem(0); bool j=fl.isName()&&fl.getName()=="/DCTDecode"; *f=j?CGPDFDataFormatJPEGEncoded:CGPDFDataFormatRaw; auto b=j?s->o.getRawStreamData():s->o.getStreamData(); return mrNSData(b->getBuffer(),b->getSize());}
}
