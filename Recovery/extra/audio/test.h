#include <stdint.h>
#include <stddef.h>
int32_t testDeliver(unsigned device,uint64_t stamp,const float *pcm,size_t count,uint64_t now);
int render(unsigned frames,double stamp,float *out);
int replay(void);
