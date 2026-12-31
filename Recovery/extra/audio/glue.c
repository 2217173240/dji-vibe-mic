#include "Buffer.h"
#include <pthread.h>
#include <sys/types.h>
#include <stdio.h>
#include <assert.h>
typedef int Driver,AudioObjectID,Address,OSStatus;
typedef unsigned UInt32;
typedef int Boolean; typedef long CFIndex;
typedef uint8_t UInt8;
struct TestPacket {uint64_t stamp; float data[VM_MAX_SAMPLES];};
typedef const struct TestPacket *CFDataRef;
static size_t packetSize;
static uint64_t clockNow;
enum { noErr = 0, kAudioHardwareIllegalOperationError=-1, kAudioHardwareBadPropertySizeError=-2 };
static OSStatus settable(Driver d,AudioObjectID o,pid_t p,Address a,Boolean *v){*v=1;return 0;}
static uint64_t mach_absolute_time(void){return clockNow;}
static const uint8_t *CFDataGetBytePtr(CFDataRef p){return (const uint8_t*)p;}
static long CFDataGetLength(CFDataRef p){return packetSize;}
static int CFGetTypeID(CFDataRef p){return 1;}
static int CFDataGetTypeID(void){return 1;}
static _Atomic UInt32 clients=1;
static pthread_mutex_t producer=PTHREAD_MUTEX_INITIALIZER;
static pid_t writer;
static uint64_t acceptAfter,lastWrite,maxAge=150000000,lease=500000000,maxGap=260000000;
static VMQueue queue;
#include "driver_set.inc"
typedef double Float64;
typedef uint64_t UInt64;static _Atomic UInt64 seed = 1;
enum { Device=2, Stream=3, kAudioHardwareBadObjectError=-3, kAudioServerPlugInIOOperationReadInput=7, kAudioTimeStampSampleTimeValid=1 };
typedef struct { struct {unsigned mFlags; double mSampleTime;} mInputTime; } AudioServerPlugInIOCycleInfo;
static atomic_flag rendering = ATOMIC_FLAG_INIT;
static struct {
    Float64 time;
    UInt64 generation;
    UInt32 count;
    float samples[MaxRender];
} lastRead;
#include "driver_run.inc"

int32_t testDeliver(unsigned device,uint64_t stamp,const float *pcm,size_t count,uint64_t now){
    struct TestPacket data={.stamp=stamp};
    CFDataRef ref=&data;
    clockNow=now;
    packetSize=sizeof(uint64_t)+count*sizeof(float);
    assert(count<=VM_MAX_SAMPLES);
    if(count) memcpy(data.data,pcm,count*sizeof(float));
    int32_t result = set(0,2,1,0,0,NULL,sizeof(ref),&ref);
    printf("deliver device=%u count=%zu status=%d epoch=%u head=%lu tail=%lu\n",device,count,result,queue.epoch,queue.head,queue.tail);
    return result;
}
int render(unsigned frames,double stamp,float *out){
    AudioServerPlugInIOCycleInfo info = {.mInputTime = {.mFlags = 1,.mSampleTime = stamp}};
    return run(0,2,3,1,7,frames,&info,out,NULL);
}
int replay(void){
    float out[128];
    unsigned old=0,fresh=0,silent=0;
    for (int i=0;i<40;i++){
        assert(render(128,i*128,out)==0);
        for(int j=0;j<128;j++){old+=out[j]>0;fresh+=out[j]<0;silent+=out[j]==0;}
    }
    printf("positive from old=%u negative from fresh=%u silence=%u\n",old,fresh,silent);
    return old;
}
