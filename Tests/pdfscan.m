#import "MRPDFScan.h"
const void*mrNSData(const void*b,size_t n){ return (void*)CFBridgingRetain([NSData dataWithBytes:b length:n]); }
int main(int c,char**v){ @autoreleasepool{ int bad=0; for(int i=1;i<c;i++){ NSString*n=[@(v[i]) lastPathComponent]; double b[4]; CGPDFPageRef p=fakePage(v[i],b); NSData*d=MRPDFPageJPEG(p,CGRectMake(b[0],b[1],b[2]-b[0],b[3]-b[1])); BOOL want=[n hasPrefix:@"yes"],ok=want==(d!=nil); if(!ok) bad++; printf("%s %s%s\n",ok?"ok  ":"FAIL",n.UTF8String,d?" (direct)":" (drawn by iOS)"); } printf(bad?"%d PDF CASES FAILED\n":"PDF CASES PASSED\n",bad); return bad; } }
