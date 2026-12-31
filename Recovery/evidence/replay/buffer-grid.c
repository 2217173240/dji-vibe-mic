/* Run against the real capture queue in Driver/Buffer.h. No OS device access. */
#include "Buffer.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <inttypes.h>

static uint64_t state;
static uint32_t next(void) {
    state=state*UINT64_C(6364136223846793005)+UINT64_C(1442695040888963407);
    return (uint32_t)(state>>32);
}
static float src[VM_MAX_CAPTURE];
static unsigned sizeFor(unsigned fixed,unsigned index) {
    if(fixed) return fixed;
    static const unsigned pattern[]={960,1200,1440,960,1440,1920,1200,1680,960,1200};
    return pattern[index%(sizeof pattern /sizeof *pattern)];
}
static void simulate(unsigned fixed,unsigned block,int ppm,unsigned maxDelay,unsigned seconds,int profile) {
    VMQueue q={0};
    float out[MaxRender];
    state=17789;
    const double rate=1.0+ppm/1000000.;
    uint64_t total=0,late=0,underruns=0,dropouts=0,excess=0,events=0;
    uint64_t first=UINT64_MAX,prevArrival=0,last=0,maxInterval=0;
    unsigned n=sizeFor(fixed,0);
    uint64_t arrival=(uint64_t)llround(n/rate);
    double minfill=1e9,maxfill=0,sumfill=0;
    unsigned count=0,seq=0;
    for(uint64_t t=0;t+block<=VM_RATE*seconds;t+=block) {
        while(arrival<=t) {
            for(unsigned off=0;off<n;off+=VM_MAX_SAMPLES) {
                unsigned part=n-off;
                if(part>VM_MAX_SAMPLES)part=VM_MAX_SAMPLES;
                push(&q,(uint8_t*)src,part,arrival,VM_RATE*VM_STREAM_GAP_MS/1000);
            }
            total+=n;
            if(prevArrival && arrival-prevArrival>maxInterval) maxInterval=arrival-prevArrival;
            prevArrival=arrival;
            n=sizeFor(fixed,++seq);
            uint64_t delay=next()%(maxDelay*48+1);
            if(profile==1) delay=(seq%37==0?maxDelay*48:0);
            if(profile==2) delay=(seq%2==0?maxDelay*48:0);
            uint64_t at=(uint64_t)llround((total+n)/rate)+delay;
            arrival=(at>prevArrival?at:prevArrival);
            assert(q.head==total && q.tail<=q.head && q.head-q.tail<=Capacity);
        }
        uint64_t before=q.tail;
        pull(&q,out,block);
        assert(q.head>=q.tail && q.tail>=before && q.head-q.tail<=Capacity);
        unsigned rendered=0;
        for(unsigned k=0;k<block;k++) {
            if(out[k]==0) {
                if(first!=UINT64_MAX) {
                    if(last+1!=t+k)dropouts++;
                    last=t+k;
                    underruns++;
                    if(t+k>VM_RATE*2) late++;
                }
            } else {
                assert(out[k]==.25f);
                rendered++;
                if(first==UINT64_MAX) first=t+k;
            }
        }
        uint64_t upper=(rendered*1002u+999)/1000u;
        if(q.tail-before>upper) {
            uint64_t over=q.tail-before-upper;
            // One stranded last sample can be thrown away on underflow.
            if(over>1 || rendered==block) { excess+=over;events++; }
        }
        if(t>VM_RATE*2 && first!=UINT64_MAX){
            double fill=(q.head-q.tail)/48.;
            if(fill<minfill)minfill=fill;
            if(fill>maxfill)maxfill=fill;
            sumfill+=fill;count++;
        }
    }
    assert(count && first!=UINT64_MAX);
    printf("%u,%u,%d,%u,%d,%u,%.5f,%.5f,%.5f,%.5f,%.5f,%"PRIu64",%"PRIu64",%"PRIu64",%"PRIu64",%"PRIu64",%u\n",
        fixed,block,ppm,maxDelay,profile,seconds,first/48.,maxInterval/48.,minfill,sumfill/count,maxfill,
        dropouts,underruns,late,events,excess,(unsigned)q.epoch);
}
int main(int argc,char **argv){
    assert(argc==2);
    int run=atoi(argv[1]);
    if(!run) {
        puts("burst_frames,render_frames,producer_ppm,delay_cap_ms,profile,duration_s,first_ms,max_arrival_gap_ms,min_fill_ms,mean_fill_ms,max_fill_ms,silence_runs,silent_samples,silent_samples_after_2s,skip_events,skipped_lower_bound,epochs");
        return 0;
    }
    for(int i=0;i<VM_MAX_CAPTURE;i++) src[i]=.25f;
    const unsigned sizes[]={0,240,480,960,1200,1920,3840,4096,8192};
    const unsigned quantum[]={64,128,256,480,512,1024,2048,4096,8192,16384};
    const unsigned jitter[]={0,4,8,10,12,16,24,40,60};
    const int drifts[]={-2000,-500,-200,0,200,500,2000};
    if(run>=1 && run<=9){
        for(unsigned j=0;j<sizeof quantum/sizeof *quantum;j++) {
            for(unsigned p=0;p<sizeof drifts/sizeof *drifts;p++)
                simulate(sizes[run-1],quantum[j],drifts[p],4,40,0);
            for(unsigned a=0;a<sizeof jitter/sizeof *jitter;a++)
                for(int profile=0;profile<3;profile++)
                    simulate(sizes[run-1],quantum[j],0,jitter[a],18,profile);
        }
    }else if(run==10){
        for(int d=-4000;d<=4000;d+=250)
            for(int bw=128;bw<=4096;bw*=4)simulate(1200,bw,d,4,120,0);
    }else return 1;
    return 0;
}
