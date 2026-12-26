#ifndef SELECTPACMAN_SOUND_SYNTH_H
#define SELECTPACMAN_SOUND_SYNTH_H
#include <stdint.h>
#include <stddef.h>
#include <math.h>
#include <string.h>
// Newly composed short chiptune cues; no sampled commercial audio.
enum { SPFX_DOT, SPFX_POWER, SPFX_GHOST, SPFX_DEATH, SPFX_LEVEL, SPFX_EXTRA, SPFX_READY, SPFX_OVER, SPFX_COUNT };
typedef struct { double hz, seconds; } SPNote;
static const SPNote spNotes[SPFX_COUNT][6]={
 {{392,.028},{294,.028},{0,0}},
 {{294,.04},{440,.05},{587.33,.07},{0,0}},
 {{523.25,.04},{659.25,.04},{783.99,.04},{1046.5,.09},{0,0}},
 {{659.25,.07},{523.25,.07},{392,.07},{330,.08},{261.63,.07},{196,.16}},
 {{392,.05},{523.25,.05},{659.25,.05},{783.99,.05},{1046.5,.12},{0,0}},
 {{880,.04},{1174.66,.04},{1567.98,.12},{0,0}},
 {{392,.08},{523.25,.08},{659.25,.08},{783.99,.16},{0,0}},
 {{392,.10},{349.23,.10},{329.63,.10},{261.63,.20},{196,.25},{0,0}}
};
#define SP_SOUND_RATE 22050
static size_t SPSoundFrames(int effect){if(effect<0||effect>=SPFX_COUNT)return 0;size_t n=0;for(int i=0;i<6&&spNotes[effect][i].seconds>0;i++)n+=(size_t)(spNotes[effect][i].seconds*SP_SOUND_RATE);return n;}
static size_t SPWaveSize(int effect){size_t frames=SPSoundFrames(effect);return frames?44+frames*2:0;}
static void SPLE16(unsigned char *p,uint16_t v){p[0]=(unsigned char)v;p[1]=(unsigned char)(v>>8);}
static void SPLE32(unsigned char *p,uint32_t v){for(int i=0;i<4;i++)p[i]=(unsigned char)(v>>(8*i));}
static size_t SPMakeWave(int effect,unsigned char *out,size_t capacity){
 size_t total=SPWaveSize(effect);if(!total||!out||capacity<total)return 0;memset(out,0,total);
 memcpy(out,"RIFF",4);SPLE32(out+4,(uint32_t)(total-8));memcpy(out+8,"WAVEfmt ",8);SPLE32(out+16,16);SPLE16(out+20,1);SPLE16(out+22,1);SPLE32(out+24,SP_SOUND_RATE);SPLE32(out+28,SP_SOUND_RATE*2);SPLE16(out+32,2);SPLE16(out+34,16);memcpy(out+36,"data",4);SPLE32(out+40,(uint32_t)(total-44));
 size_t offset=44;const double tau=6.283185307179586;
 for(int note=0;note<6&&spNotes[effect][note].seconds>0;note++){
  SPNote n=spNotes[effect][note];size_t count=(size_t)(n.seconds*SP_SOUND_RATE);
  for(size_t j=0;j<count;j++){
   double t=(double)j/SP_SOUND_RATE;double tail=(double)(count-1-j)/SP_SOUND_RATE;
   double envelope=fmin(1,fmin(t/.003,tail/.012));
   double phase=tau*n.hz*t;double wave=sin(phase)+.24*sin(3*phase)+.10*sin(5*phase);
   int16_t sample=(int16_t)(wave*envelope*.14*32767.0);SPLE16(out+offset,(uint16_t)sample);offset+=2;
  }
 }
 return offset;
}
#endif
