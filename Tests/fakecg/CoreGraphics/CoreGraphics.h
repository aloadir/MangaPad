// CGPDF look-alike on top of qpdf, enough to run MRPDFScan.m on real PDF files.
#pragma once
#include <stdbool.h>
#include <stddef.h>
#ifdef __OBJC__
#import <CoreFoundation/CFCGTypes.h>
#else
typedef double CGFloat; typedef struct{CGFloat x,y;}CGPoint; typedef struct{CGFloat width,height;}CGSize; typedef struct{CGPoint origin;CGSize size;}CGRect;
#endif
typedef struct{CGFloat a,b,c,d,tx,ty;}MRAff;
#define CGAffineTransform MRAff
#define CGAffineTransformIdentity ((MRAff){1,0,0,1,0,0})
static inline MRAff CGAffineTransformMake(double a,double b,double c,double d,double x,double y){ MRAff m={a,b,c,d,x,y}; return m; }
static inline MRAff CGAffineTransformConcat(MRAff p,MRAff q){ MRAff m={p.a*q.a+p.b*q.c,p.a*q.b+p.b*q.d,p.c*q.a+p.d*q.c,p.c*q.b+p.d*q.d,p.tx*q.a+p.ty*q.c+q.tx,p.tx*q.b+p.ty*q.d+q.ty}; return m; }
#ifndef CGRectMake
static inline CGRect MRRect(double x,double y,double w,double h){ CGRect r; r.origin.x=x; r.origin.y=y; r.size.width=w; r.size.height=h; return r; }
#define CGRectMake MRRect
#endif
typedef double CGPDFReal; typedef long CGPDFInteger; typedef enum{CGPDFDataFormatRaw,CGPDFDataFormatJPEGEncoded,CGPDFDataFormatJPEG2000}CGPDFDataFormat; enum{kCGPDFObjectTypeDictionary=8,kCGPDFObjectTypeStream=9};
typedef struct Pg*CGPDFPageRef; typedef struct Ob*CGPDFObjectRef; typedef struct Ob*CGPDFDictionaryRef; typedef struct Ob*CGPDFStreamRef; typedef struct Ob*CGPDFArrayRef; typedef struct Tb*CGPDFOperatorTableRef; typedef struct Pg*CGPDFContentStreamRef; typedef struct Sc*CGPDFScannerRef; typedef void(*CGPDFOperatorCallback)(CGPDFScannerRef,void*);
#ifdef __cplusplus
extern "C"{
#endif
int CGPDFPageGetRotationAngle(CGPDFPageRef); CGPDFOperatorTableRef CGPDFOperatorTableCreate(void); void CGPDFOperatorTableSetCallback(CGPDFOperatorTableRef,const char*,CGPDFOperatorCallback); void CGPDFOperatorTableRelease(CGPDFOperatorTableRef);
CGPDFContentStreamRef CGPDFContentStreamCreateWithPage(CGPDFPageRef); void CGPDFContentStreamRelease(CGPDFContentStreamRef); CGPDFScannerRef CGPDFScannerCreate(CGPDFContentStreamRef,CGPDFOperatorTableRef,void*); bool CGPDFScannerScan(CGPDFScannerRef); void CGPDFScannerRelease(CGPDFScannerRef); CGPDFContentStreamRef CGPDFScannerGetContentStream(CGPDFScannerRef);
bool CGPDFScannerPopNumber(CGPDFScannerRef,CGPDFReal*); bool CGPDFScannerPopInteger(CGPDFScannerRef,CGPDFInteger*); bool CGPDFScannerPopName(CGPDFScannerRef,const char**); CGPDFObjectRef CGPDFContentStreamGetResource(CGPDFContentStreamRef,const char*,const char*); bool CGPDFObjectGetValue(CGPDFObjectRef,int,void*); CGPDFDictionaryRef CGPDFStreamGetDictionary(CGPDFStreamRef);
bool CGPDFDictionaryGetObject(CGPDFDictionaryRef,const char*,CGPDFObjectRef*); bool CGPDFDictionaryGetDictionary(CGPDFDictionaryRef,const char*,CGPDFDictionaryRef*); bool CGPDFDictionaryGetArray(CGPDFDictionaryRef,const char*,CGPDFArrayRef*); bool CGPDFDictionaryGetName(CGPDFDictionaryRef,const char*,const char**); bool CGPDFDictionaryGetNumber(CGPDFDictionaryRef,const char*,CGPDFReal*); bool CGPDFDictionaryGetInteger(CGPDFDictionaryRef,const char*,CGPDFInteger*); bool CGPDFArrayGetName(CGPDFArrayRef,size_t,const char**);
const void*CGPDFStreamCopyData(CGPDFStreamRef,CGPDFDataFormat*); const void*mrNSData(const void*,size_t);
CGPDFPageRef fakePage(const char*file,double*box);
#ifdef __cplusplus
}
#endif
#if defined(__OBJC__) && !defined(MR_BRIDGE)
#define MR_BRIDGE
static inline id CFBridgingRelease(const void *x){ return (__bridge_transfer id)x; }
static inline const void *CFBridgingRetain(id x){ return (__bridge_retained void *)x; }
#endif
