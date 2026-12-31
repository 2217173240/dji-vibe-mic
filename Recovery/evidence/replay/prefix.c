/* Same visible prefix. Only future sizes differ. Use real queue and constant nonzero input. */
#include "Buffer.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
static float data[1920], out[480];
int main(void){
    for(int i=0;i<1920;i++)data[i]=.25f;
    puts("profile,tick,arrived,published,first,zero_after_start,needed,available_at_min_rate,forced_shortage");
    for(int mixed=0;mixed<2;mixed++){
        VMQueue q={0};
        int next=960,first=-1,zeros=0;
        for(int t=0;t<480*20;t+=480){
            int in=0;
            while(t>=next){
                int count=(mixed && next==4224)?1920:960;
                push(&q,(const uint8_t*)data,count,next,12480);
                in+=count;
                next= mixed && next==1920 ? 4224 : next+960;
            }
            pull(&q,out,480);
            int z=0;
            for(int k=0;k<480;k++){
                if(out[k]!=0){
                    assert(out[k]==.25f);
                    if(first<0)first=t+k;
                }else if(first>=0){zeros++;z++;}
            }
            int can=q.head>1?(int)(((q.head-1)*1000+997)/998):0;
            int need=first<0?0:t+480-first;
            int shortfall=need>can?need-can:0;
            assert(!q.epoch && q.tail<=q.head);
            if(t==1920)assert(first==1920 && q.head==1920);
            if(t==3840&&mixed){
                assert(shortfall>0 && z>0 && q.head==1920);
                assert(zeros>=shortfall);
            }
            if(t<3840)assert(!z);
            printf("%s,%d,%d,%"PRIu64",%d,%d,%d,%d,%d\n",mixed?"variable":"fixed",t,in,(uint64_t)q.head,first,z,need,can,shortfall);
        }
        if(mixed)assert(zeros>0);else assert(!zeros);
    }
}
