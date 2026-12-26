#include "../IntroColors.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 for(int step=0;step<=62;step++){
  double t=step*.01;int mask=0;
  for(size_t letter=0;letter<7;letter++){
   SPIntroColorSample v=SPIntroColorAt(letter,t);
   assert(v.from>=0&&v.from<7&&v.to>=0&&v.to<7&&v.to==(v.from+1)%7&&v.mix>=0&&v.mix<=1);
   mask|=1<<v.from;
  }assert(mask==127);
 }
 for(size_t letter=0;letter<100;letter++){
  SPIntroColorSample a=SPIntroColorAt(letter,0),b=SPIntroColorAt(letter,.25);
  assert(a.mix==0&&b.mix==.5&&a.from==b.from);
  assert(SPIntroColorAt(letter,-1).from==a.from);
  assert(SPIntroColorAt(letter,NAN).from==a.from);
  assert(SPIntroColorAt(letter,99).from==SPIntroColorAt(letter,1).from);
  assert(SPIntroColorAt(letter+7,0).from==a.from);
 }
 puts("PASS: independent per-letter palette offsets, smooth blending, bounded entry duration and invalid-time safety");return 0;}
