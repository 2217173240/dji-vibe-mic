from pathlib import Path
import sys
phase=sys.argv[1]
mode=sys.argv[2]
driver=Path(phase+'/Driver/DictationInput.c').read_text()
host=Path('after/Tests/HAL/Host.c').read_text()
def block(src,first,end):
    offset=src.index(first)
    return src[offset:src.index(end,offset)]
print('''
#include "Buffer.h"
#include <pthread.h>
#include <sys/types.h>
#include <unistd.h>
#include <stdio.h>
#include <assert.h>
#include <stdlib.h>
typedef int AudioObjectID,Address,OSStatus;
typedef unsigned UInt32;
typedef uint64_t UInt64;
typedef double Float64;
typedef int Boolean; typedef long CFIndex;
typedef uint8_t UInt8;
struct TestPacket {uint64_t stamp; float data[VM_MAX_SAMPLES];};
typedef const struct TestPacket *CFDataRef;
enum { noErr=0, kAudioHardwareIllegalOperationError=-1, kAudioHardwareBadPropertySizeError=-2, Device=2, Stream=3, Period=16384, kAudioHardwareBadObjectError=-3, kAudioServerPlugInIOOperationReadInput=7, kAudioTimeStampSampleTimeValid=1 };
typedef struct { struct {unsigned mFlags; double mSampleTime;} mInputTime; } AudioServerPlugInIOCycleInfo;
typedef struct DriverTable *Table;
typedef Table *Driver;
struct DriverTable {
    OSStatus (*StartIO)(Driver,AudioObjectID,UInt32);
    OSStatus (*StopIO)(Driver,AudioObjectID,UInt32);
    OSStatus (*DoIOOperation)(Driver,AudioObjectID,AudioObjectID,UInt32,UInt32,UInt32,const AudioServerPlugInIOCycleInfo*,void*,void*);
};
static size_t packetSize;
static uint64_t clockNow=100;
static OSStatus settable(Driver d,AudioObjectID o,pid_t p,Address a,Boolean *v){*v=1;return 0;}
static uint64_t mach_absolute_time(void){return clockNow+=1000;}
static const uint8_t *CFDataGetBytePtr(CFDataRef p){return (const uint8_t*)p;}
static long CFDataGetLength(CFDataRef p){return packetSize;}
static int CFGetTypeID(CFDataRef p){return 1;}
static int CFDataGetTypeID(void){return 1;}
''')
print(block(driver,'static _Atomic UInt32 references','static ULONG retain'))
print(block(driver,'static OSStatus set(','static OSStatus clockStamp('))
run=block(driver,'static OSStatus run(','static AudioServerPlugInDriverInterface table =')
if mode=='race':
    print('static bool armed=false;')
    run=run.replace('memcpy(buffer, lastRead.samples, frames * sizeof(float));','memcpy(buffer, lastRead.samples, frames * sizeof(float)); if (armed) { armed=false; flush(&queue); }')
if mode=='noseed':
    run=run.replace('lastRead.generation == generation &&','1 &&')
if mode=='forget':
    run=run.replace('generation != atomic_load(&seed)) {','generation != atomic_load(&seed)) { lastRead.count=0;')
print(run)
print('''
static struct DriverTable methods = { .StartIO=start,.StopIO=stop,.DoIOOperation=run };
static Table refTable = &methods;
static Driver driver = &refTable;
static AudioObjectID device=Device,stream=Stream;
static OSStatus sendData(const void *bytes,int n){
    struct TestPacket data={.stamp=mach_absolute_time()};
    CFDataRef ref=&data;
    packetSize=sizeof(uint64_t)+n;
    assert((size_t)n<=VM_MAX_SAMPLES*sizeof(float));
    if(n)memcpy(data.data,bytes,n);
    return set(driver,2,1,0,0,NULL,sizeof(ref),&ref);
}
''')
print(block(host,'static void consume(', 'static void checkLateFlush('))
print(block(host,'static void checkRepeatedReads(', 'static atomic_bool done;'))
print('''int main(){
    maxGap=260000000; maxAge=150000000; lease=500000000;
    for(int k=0;k<100;k++)checkRepeatedReads();
    puts("PASS: same-time two-client host regression, flush with fresh samples, new StartIO (100 times)");''')
if mode=='race' or mode=='forget':
    print('''    float out[512],pcm[960];
    AudioServerPlugInIOCycleInfo cycle = {.mInputTime={.mFlags=1,.mSampleTime=0}};
    assert(!start(driver,Device,1));assert(!start(driver,Device,2));
    for(int i=0;i<960;i++)pcm[i] = .25f;
    for(int i=0;i<3;i++)assert(!sendData(pcm,sizeof(pcm)));
    assert(!run(driver,Device,Stream,1,7,512,&cycle,out,NULL));
    assert(out[0]==.25f);''')
    if mode=='race':
        print('''    armed = true;
        assert(!run(driver,Device,Stream,2,7,512,&cycle,out,NULL));
        assert(!armed);
        for(int i=0;i<512;i++)assert(out[i]==0);''')
    else:
        print('    flush(&queue);')
    print('''    for(int i=0;i<960;i++)pcm[i] = -.25f;
    for(int i=0;i<3;i++)assert(!sendData(pcm,sizeof(pcm)));
    uint64_t tail=queue.tail;
    for(int i=0;i<10000;i++){
        unsigned size=i%3==0 ? 0 : i%3==1 ? 128 : 512;
        assert(!run(driver,Device,Stream,2,7,size,&cycle,out,NULL));
        for(unsigned j=0;j<size;j++)assert(out[j]==0);
        assert(queue.tail==tail);
    }
    cycle.mInputTime.mSampleTime=512;
    assert(!run(driver,Device,Stream,1,7,512,&cycle,out,NULL));
    for(int i=0;i<512;i++)assert(out[i]==-.25f);
    puts("PASS: 10,000 stale repeats advance no PCM, new data delivered next cycle");''')
print('}')
