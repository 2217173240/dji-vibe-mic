// Frame-only adapter. "product" is VMDecode with exactly the product setup.
// hr is an offline library control and is never selected by the app here.
#include "MicAudio.h"
#include <lc3.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <assert.h>
#include <stdint.h>
int main(int argc,char **argv){
    assert(argc==2 && sizeof(float)==4 && VM_SAMPLES==240 && VM_BYTES==111);
    const int encode=!strncmp(argv[1],"enc-",4),hr=strstr(argv[1],"-hr")!=NULL;
    float pcm[VM_SAMPLES];
    uint8_t payload[VM_BYTES];
    if(encode){
        void *mem=calloc(1,lc3_hr_encoder_size(hr,VM_FRAME_US,VM_RATE));
        assert(mem);
        lc3_encoder_t e=lc3_hr_setup_encoder(hr,VM_FRAME_US,VM_RATE,0,mem);
        assert(e);
        while(fread(pcm,sizeof(pcm),1,stdin)==1){
            int rc=lc3_encode(e,LC3_PCM_FORMAT_FLOAT,pcm,1,VM_BYTES,payload);
            assert(rc==0);
            assert(fwrite(payload,sizeof(payload),1,stdout)==1);
        }
        free(mem);
    }else{
        VMCodec *product=VMCodecCreate();
        void *mem=calloc(1,lc3_hr_decoder_size(hr,VM_FRAME_US,VM_RATE));
        assert(mem && product);
        lc3_decoder_t d=lc3_hr_setup_decoder(hr,VM_FRAME_US,VM_RATE,0,mem);
        assert(d);
        while(fread(payload,sizeof(payload),1,stdin)==1){
            int32_t rc;
            if (hr)rc=lc3_decode(d,payload,VM_BYTES,LC3_PCM_FORMAT_FLOAT,pcm,1);
            else {
                rc=VMDecode(product,payload,pcm);
                float other[VM_SAMPLES];
                assert(rc==lc3_decode(d,payload,VM_BYTES,LC3_PCM_FORMAT_FLOAT,other,1));
                assert(!memcmp(pcm,other,sizeof(pcm)));
            }
            assert(fwrite(&rc,sizeof(rc),1,stdout)==1);
            assert(fwrite(pcm,sizeof(pcm),1,stdout)==1);
        }
        free(mem);
        VMCodecDestroy(product);
    }
    return (ferror(stdin) || ferror(stdout))?2:0;
}
