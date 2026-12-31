/* Differential experiment. Build against original and experimental headers. */
#include "Buffer.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <inttypes.h>

static uint64_t state;
static uint32_t next(void){
    state=state*UINT64_C(6364136223846793005)+UINT64_C(1442695040888963407);
    return (uint32_t)(state>>32);
}

static unsigned sizeFor(int family,int i){
    static const unsigned mix[]={4,5,6,4,6,8,5,7,4,5};
    switch(family){
        case 0:return mix[i%10]*240;
        case 1:return (4+next()%5)*240;
        case 2:return (4+next()%3)*240;
        case 3:return (4+next()%8)*240;
        case 4:return (4+next()%13)*240;
        case 5:return (i%2?8:4)*240;
        case 6:return (i%4==3?8:4)*240;
        case 7:return (i%4==3?8192:1920);
        case 8:return 1200;
        case 9:return 960;
        default:abort();
    }
}

static void simulate(int family,int seed,unsigned block,unsigned maxDelay,unsigned phase){
    VMQueue q={0};
    float pcm[VM_MAX_CAPTURE], out[1024];
    for(int i=0;i<VM_MAX_CAPTURE;i++)pcm[i]=.25f;
    state=(uint64_t)seed+17789;
    unsigned n=sizeFor(family,0),arrival=n,produced=0,seq=0;
    int start=-1,zeros=0,edges=0,prev=0,excess=0;
    for(unsigned t=phase;t<VM_RATE;t+=block){
        while(arrival<=t){
            for(unsigned i=0;i<n;i+=VM_MAX_SAMPLES){
                unsigned count=(n-i>VM_MAX_SAMPLES?VM_MAX_SAMPLES:n-i);
                push(&q,(uint8_t*)pcm,count,arrival,12480);
            }
            produced+=n;
            n=sizeFor(family,++seq);
            unsigned at=produced+n+next()%(maxDelay*48+1);
            if(at>arrival)arrival=at;
        }
        unsigned before=q.tail;
        pull(&q,out,block);
        assert(q.tail>=before && q.tail<=q.head && !q.epoch);
        if(q.tail-before>(1002*block+999)/1000+1)excess+=q.tail-before-block;
        for(unsigned j=0;j<block;j++){
            if(out[j]==0){
                if(start>=0){zeros++;if(!prev)edges++;prev=1;}
            }else{
                assert(out[j]==.25f);
                prev=0;
                if(start==-1)start=t+j;
            }
        }
    }
    assert(start>=0);
    printf("%u,%d,%u,%u,%u,%d,%d,%d,%d\n",family,seed,block,maxDelay,phase,start,zeros,edges,excess);
}
int main(void){
    puts("family,seed,render,delay_ms,phase,first,zeros,runs,skip_est");
    const unsigned render[]={128,256,480,512,1024};
    const unsigned delay[]={0,4,8,10,16};
    for(int f=0;f<10;f++)for(unsigned b=0;b<5;b++)for(unsigned d=0;d<5;d++)
        for(int seed=0;seed<48;seed++)
            simulate(f,seed,render[b],delay[d],seed%4*(render[b]/4));
}
