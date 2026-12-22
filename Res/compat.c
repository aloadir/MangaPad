// Support function clang expects for availability checks; this app targets iOS 9.3 only.
int __isPlatformVersionAtLeast(unsigned p, unsigned a, unsigned b, unsigned c){ (void)p; (void)c; return a<9 || (a==9 && b<=3); }
int __isOSVersionAtLeast(int a, int b, int c){ (void)c; return a<9 || (a==9 && b<=3); }
