#include "../SoundSynth.h"
#include <stdio.h>
#include <stdlib.h>
#include <assert.h>
static uint32_t le32(const unsigned char *p){return (uint32_t)p[0]|((uint32_t)p[1]<<8)|((uint32_t)p[2]<<16)|((uint32_t)p[3]<<24);}
static uint16_t le16(const unsigned char *p){return (uint16_t)((uint16_t)p[0]|((uint16_t)p[1]<<8));}
int main(void){
 assert(!SPWaveSize(-1));assert(!SPWaveSize(SPFX_COUNT));assert(!SPMakeWave(0,NULL,0));
 size_t totalDuration=0;
 for(int effect=0;effect<SPFX_COUNT;effect++){
  size_t size=SPWaveSize(effect);unsigned char *data=malloc(size);assert(data);
  assert(!SPMakeWave(effect,data,size-1));assert(SPMakeWave(effect,data,size)==size);
  assert(!memcmp(data,"RIFF",4)&&!memcmp(data+8,"WAVEfmt ",8)&&!memcmp(data+36,"data",4));
  assert(le32(data+4)==size-8);assert(le32(data+40)==size-44);assert(le32(data+24)==SP_SOUND_RATE);
  assert(le16(data+20)==1&&le16(data+22)==1&&le16(data+32)==2&&le16(data+34)==16);
  assert(data[44]==0&&data[45]==0&&data[size-2]==0&&data[size-1]==0);
  double duration=(double)(size-44)/(2*SP_SOUND_RATE);assert(duration>.015&&duration<1);totalDuration+=size;
  int peak=0,nonzero=0;
  for(size_t i=44;i<size;i+=2){
   int sample=(int16_t)((uint16_t)data[i]|((uint16_t)data[i+1]<<8));
   if(abs(sample)>peak)peak=abs(sample);if(sample)nonzero++;
  }
  assert(peak>1000&&peak<7000);assert(nonzero>10);free(data);
 }
 assert(totalDuration>8*1000);
 printf("PASS: %d synthesized WAV cues, RIFF headers, durations, amplitude, endpoint fades and capacity guards.\n",SPFX_COUNT);return 0;
}
