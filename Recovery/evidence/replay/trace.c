#include "Buffer.h"
#include <stdio.h>
#include <inttypes.h>
#include <assert.h>
static uint64_t state;
static uint32_t next(void){
    state=state*UINT64_C(6364136223846793005)+UINT64_C(1442695040888963407);
    return (uint32_t)(state>>32);
}
int main(void) {
    float x[1920], out[512];
    const unsigned pattern[]={960,1200,1440,960,1440,1920,1200,1680,960,1200};
    for (unsigned i=0;i<1920;i++)x[i]=.25f;
    puts("render,delay_cap_ms,t_samples,ingress_ts,packet_frames,queue_before,peak,waited_before,leading_silence,nonzero,tail_silence,queue_after,primed_after");
    for(unsigned block=480;block<=512;block+=32)for(unsigned cap=8;cap<=10;cap+=2){
        VMQueue q={0};state=17789;
        unsigned t=0, arrival=pattern[0], total=0, seq=0;
        while(t<VM_RATE/2) {
            unsigned amount=0,at=0;
            if (arrival<=t){
                at=arrival;
                amount=pattern[seq++%10];
                push(&q,(uint8_t*)x,amount,arrival,12480);
                total+=amount;
                arrival=total+pattern[seq%10]+next()%(cap*48+1);
                assert(arrival>t);
            }
            unsigned before=q.head-q.tail, peak=q.burst, waited=q.waited;
            pull(&q,out,block);
            unsigned n=0, leading=0;
            while(leading<block && out[leading]==0)leading++;
            while(leading+n<block && out[leading+n]==.25f)n++;
            for(unsigned k=leading+n;k<block;k++)assert(out[k]==0);
            printf("%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%d\n",block,cap,t,at,amount,before,peak,waited,leading,n,block-leading-n,(unsigned)(q.head-q.tail),q.primed);
            t+=block;
        }
    }
}

