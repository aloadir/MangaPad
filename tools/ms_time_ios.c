/* iOS 9 has no clock_gettime(): use the monotonic mach clock. */
#include "mbedtls/platform_time.h"
#include <mach/mach_time.h>
mbedtls_ms_time_t mbedtls_ms_time(void){ static mach_timebase_info_data_t t; if(!t.denom) mach_timebase_info(&t); return (mbedtls_ms_time_t)((double)mach_absolute_time()*t.numer/t.denom/1e6); }
