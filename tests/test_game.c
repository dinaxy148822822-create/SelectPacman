#include "../Game.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>

static void advance(Game *g,double seconds,double step){
 int n=(int)(seconds/step+0.5);if(n<1)n=1;
 for(int i=0;i<n;i++)updateGame(g,step);
}
static void startPlaying(Game *g,uint32_t seed){
 gameNew(g,seed);
 advance(g,1.6,0.05);
 assert(g->phase==SP_PHASE_PLAY);
}
static void checkMaze(void){
 int power=0,dots=0,open=0;
 for(int y=0;y<SP_GH;y++){
  assert((int)strlen(spMaze[y])==SP_GW);
  for(int x=0;x<SP_GW;x++){
   char c=spMaze[y][x];
   assert(strchr("#.o_-H ",c)!=NULL);
   assert(spMaze[y][x]==spMaze[y][SP_GW-1-x]);
   if(c=='o')power++;
   if(c=='.'||c=='o')dots++;
   if(c=='_'||c=='.'||c=='o')open++;
  }
 }
 assert(power==6&&dots==201&&open==207);
 assert(spMaze[SP_START_Y][SP_START_X]=='_');
 assert(spMaze[SP_DOOR_Y][SP_DOOR_X]=='-');
 assert(!spPacWalkable(SP_DOOR_X,SP_DOOR_Y));
 assert(!spPacWalkable(SP_HOUSE_X,SP_HOUSE_Y));
 assert(spGhostWalkable(SP_HOUSE_X,SP_HOUSE_Y,1));
 assert(!spGhostWalkable(SP_HOUSE_X,SP_HOUSE_Y,0));
 assert(spGhostWalkable(SP_DOOR_X,SP_DOOR_Y,0)==0);
 assert(spGhostWalkable(SP_DOOR_X,SP_DOOR_Y,1));
 /* Flood fill the Pac-Man graph from the start tile. */
 static uint8_t seen[SP_GH][SP_GW];memset(seen,0,sizeof seen);
 int qx[SP_GW*SP_GH],qy[SP_GW*SP_GH],head=0,tail=0;
 seen[SP_START_Y][SP_START_X]=1;qx[tail]=SP_START_X;qy[tail]=SP_START_Y;tail++;
 while(head<tail){
  int x=qx[head],y=qy[head];head++;
  for(int d=0;d<4;d++){
   int nx=spWrapX(x+spDX[d]),ny=y+spDY[d];
   if(!spInBounds(nx,ny)||seen[ny][nx]||!spPacWalkable(nx,ny))continue;
   seen[ny][nx]=1;qx[tail]=nx;qy[tail]=ny;tail++;
  }
 }
 assert(tail==open);
 for(int y=0;y<SP_GH;y++)for(int x=0;x<SP_GW;x++){
  char c=spMaze[y][x];
  if(c=='.'||c=='o')assert(seen[y][x]);
  if(c=='-'||c=='H')assert(!seen[y][x]);
 }
 /* Ghost graph has to reach the house through the door. */
 memset(seen,0,sizeof seen);head=tail=0;
 seen[7][SP_DOOR_X]=1;qx[tail]=SP_DOOR_X;qy[tail]=7;tail++;
 while(head<tail){
  int x=qx[head],y=qy[head];head++;
  for(int d=0;d<4;d++){
   int nx=spWrapX(x+spDX[d]),ny=y+spDY[d];
   if(!spInBounds(nx,ny)||seen[ny][nx]||!spGhostWalkable(nx,ny,1))continue;
   seen[ny][nx]=1;qx[tail]=nx;qy[tail]=ny;tail++;
  }
 }
 assert(seen[SP_HOUSE_Y][SP_HOUSE_X]&&seen[10][9]&&seen[10][11]&&seen[SP_DOOR_Y][SP_DOOR_X]);
}
static void checkNewGame(void){
 Game g;gameNew(&g,42);
 assert(gameValid(&g));assert(g.magic==SP_GAME_MAGIC);
 assert(g.phase==SP_PHASE_READY&&g.lives==3&&g.level==1&&g.score==0);
 assert(g.dotsLeft==201&&g.dotsTotal==201);
 assert(g.pac.x==SP_START_X&&g.pac.y==SP_START_Y&&g.pac.dir==SP_DIR_LEFT&&g.pac.prog==0);
 assert(g.ghosts[0].state==SP_GH_ROAM&&g.ghosts[0].x==10&&g.ghosts[0].y==7);
 for(int i=1;i<4;i++)assert(g.ghosts[i].state==SP_GH_HOUSE);
 assert(g.pellets[SP_START_Y][SP_START_X]==0);
 assert(g.pellets[1][1]==1&&g.pellets[2][1]==2&&g.pellets[15][1]==2&&g.pellets[21][1]==2&&g.pellets[21][19]==2);
 assert(g.events&SP_EV_READY);
}
static void checkMovement(void){
 Game g;startPlaying(&g,7);
 g.events=0;g.pac.dir=g.pac.nextDir=SP_DIR_RIGHT;
 int before=g.score,dots=g.dotsLeft;
 updateGame(&g,0.1);updateGame(&g,0.03);
 assert(g.pac.x==10&&g.pac.y==17&&g.pac.prog>0.69&&g.pac.prog<0.72);
 assert(g.score==before&&g.dotsLeft==dots);
 updateGame(&g,0.06);
 assert(g.pac.x==11&&g.pac.y==17&&g.pac.prog>0.0&&g.pac.prog<0.1);
 assert(g.score==before+10&&g.dotsLeft==dots-1);
 assert(g.pellets[17][11]==0&&(g.events&SP_EV_DOT));
 /* A wall keeps Pac-Man at the tile centre. */
 startPlaying(&g,8);g.pac.dir=g.pac.nextDir=SP_DIR_DOWN;
 updateGame(&g,0.5);
 assert(g.pac.x==10&&g.pac.y==17&&g.pac.prog==0);
 /* Finishing a corridor stops cleanly at its dead end. */
 startPlaying(&g,9);g.pac.x=1;g.pac.y=1;g.pac.dir=g.pac.nextDir=SP_DIR_UP;
 updateGame(&g,0.5);
 assert(g.pac.x==1&&g.pac.y==1&&g.pac.prog==0);
 /* Instant reversal mid-edge re-bases the tile and keeps movement continuous. */
 startPlaying(&g,10);g.pac.dir=g.pac.nextDir=SP_DIR_LEFT;g.pac.prog=0.4;
 spPacTurn(&g,SP_DIR_RIGHT);
 assert(g.pac.dir==SP_DIR_RIGHT&&g.pac.nextDir==SP_DIR_RIGHT);
 assert(g.pac.x==9&&g.pac.y==17&&fabs(g.pac.prog-0.6)<1e-9);
 updateGame(&g,0.01);
 assert(g.pac.x==9&&g.pac.dir==SP_DIR_RIGHT&&g.pac.prog>0.6);
 /* A queued perpendicular turn is applied on the next tile centre. */
 startPlaying(&g,11);g.pac.x=6;g.pac.y=13;g.pac.dir=g.pac.nextDir=SP_DIR_LEFT;g.pac.prog=0.5;
 spPacTurn(&g,SP_DIR_DOWN);
 assert(g.pac.dir==SP_DIR_LEFT&&g.pac.nextDir==SP_DIR_DOWN);
 updateGame(&g,0.1);
 assert(g.pac.x==5&&g.pac.y==13&&g.pac.dir==SP_DIR_DOWN&&g.pac.prog>0.0&&g.pac.prog<0.08);
 /* Direction changes are ignored once the game is over. */
 g.phase=SP_PHASE_OVER;int d=g.pac.dir;spPacTurn(&g,SP_DIR_UP);assert(g.pac.dir==d&&g.pac.nextDir==SP_DIR_DOWN);
}
static void checkPowerAndGhosts(void){
 Game g;startPlaying(&g,21);
 /* Walk down into the top-left power pellet at (1,2). */
 g.pac.x=1;g.pac.y=1;g.pac.dir=g.pac.nextDir=SP_DIR_DOWN;g.pac.prog=0;g.events=0;
 int score=g.score,dots=g.dotsLeft;
 updateGame(&g,0.1);updateGame(&g,0.09);
 assert(g.pac.x==1&&g.pac.y==2&&g.pellets[2][1]==0);
 assert(g.score==score+50&&g.dotsLeft==dots-1&&(g.events&SP_EV_POWER));
 assert(g.frightTimer>7.9&&g.ghosts[0].state==SP_GH_ROAM&&g.ghosts[0].scared==1);
 assert(g.ghosts[1].scared==0&&g.ghosts[1].state==SP_GH_HOUSE);
 assert(g.frightChain==0);
 /* Four frightened ghosts are worth 200, 400, 800 and 1600 points. */
 startPlaying(&g,22);
 g.frightTimer=5.0;g.modeTimer=25.0;g.frightChain=0;
 for(int i=0;i<4;i++){g.ghosts[i].state=SP_GH_HOUSE;g.ghosts[i].x=10;g.ghosts[i].y=9;g.ghosts[i].release=100.0;g.ghosts[i].scared=0;g.ghosts[i].prog=0;}
 g.pac.x=5;g.pac.y=13;g.pac.dir=g.pac.nextDir=SP_DIR_LEFT;g.pac.prog=0;g.score=0;
 int expected[4]={200,400,800,1600},total=0;
 for(int i=0;i<4;i++){
  g.ghosts[1].state=SP_GH_ROAM;g.ghosts[1].scared=1;g.ghosts[1].x=5;g.ghosts[1].y=13;
  g.ghosts[1].dir=SP_DIR_LEFT;g.ghosts[1].prog=0;g.ghosts[1].release=0;g.events=0;
  total+=expected[i];
  updateGame(&g,0.02);
  assert(g.phase==SP_PHASE_PLAY&&g.score==total&&(g.events&SP_EV_GHOST));
  assert(g.ghosts[1].state==SP_GH_EATEN&&g.ghosts[1].scared==0);
  assert(g.frightChain==i+1&&gameValid(&g));
 }
 /* An eaten ghost finds its way home, waits, then exits as a normal ghost. */
 startPlaying(&g,23);g.frightTimer=0;g.modeTimer=25.0;
 for(int i=0;i<4;i++){g.ghosts[i].state=SP_GH_HOUSE;g.ghosts[i].x=10;g.ghosts[i].y=9;g.ghosts[i].dir=SP_DIR_UP;g.ghosts[i].scared=0;g.ghosts[i].release=100.0;g.ghosts[i].prog=0;}
 g.pac.x=1;g.pac.y=1;g.pac.dir=g.pac.nextDir=SP_DIR_UP;g.pac.prog=0;
 g.ghosts[1].state=SP_GH_EATEN;g.ghosts[1].x=15;g.ghosts[1].y=13;g.ghosts[1].dir=SP_DIR_LEFT;g.ghosts[1].prog=0;
 int sawHouse=0,sawExit=0,sawRoam=0;
 for(int i=0;i<600;i++){
  updateGame(&g,0.02);
  assert(gameValid(&g));
  if(g.ghosts[1].state==SP_GH_HOUSE)sawHouse=1;
  if(g.ghosts[1].state==SP_GH_EXIT)sawExit=1;
  if(sawExit&&g.ghosts[1].state==SP_GH_ROAM){sawRoam=1;break;}
  assert(g.phase==SP_PHASE_PLAY);
 }
 assert(sawHouse&&sawExit&&sawRoam);
 /* A normal ghost meeting Pac-Man costs a life; DYING freezes play. */
 startPlaying(&g,24);
 g.modeTimer=25.0;g.ghosts[1].state=SP_GH_ROAM;g.ghosts[1].scared=0;g.ghosts[1].x=5;g.ghosts[1].y=13;g.ghosts[1].dir=SP_DIR_LEFT;g.ghosts[1].prog=0;g.ghosts[1].release=0;
 g.ghosts[2].state=SP_GH_HOUSE;g.ghosts[2].x=10;g.ghosts[2].y=9;g.ghosts[2].release=100;g.ghosts[3].state=SP_GH_HOUSE;g.ghosts[3].x=10;g.ghosts[3].y=9;g.ghosts[3].release=100;
 g.pac.x=5;g.pac.y=13;g.pac.dir=g.pac.nextDir=SP_DIR_LEFT;g.pac.prog=0;g.events=0;
 int dotsBefore=g.dotsLeft;
 updateGame(&g,0.02);
 assert(g.phase==SP_PHASE_DYING&&g.lives==2&&(g.events&SP_EV_DEATH));
 int px=g.pac.x,py=g.pac.y;advance(&g,0.5,0.05);
 assert(g.phase==SP_PHASE_DYING&&g.pac.x==px&&g.pac.y==py);
 advance(&g,1.2,0.05);
 assert(g.phase==SP_PHASE_READY&&(g.events&SP_EV_READY));
 assert(g.pac.x==SP_START_X&&g.pac.y==SP_START_Y&&g.ghosts[1].state==SP_GH_HOUSE&&g.ghosts[0].state==SP_GH_ROAM);
 assert(g.dotsLeft==dotsBefore);
}
static void checkLifecycle(void){
 Game g;startPlaying(&g,31);
 /* Lose all three lives and reach GAME OVER. */
 for(int life=2;life>=0;life--){
  g.phase=SP_PHASE_PLAY;g.modeTimer=25.0;g.frightTimer=0;
  for(int i=0;i<4;i++){g.ghosts[i].state=SP_GH_HOUSE;g.ghosts[i].x=10;g.ghosts[i].y=9;g.ghosts[i].prog=0;g.ghosts[i].scared=0;g.ghosts[i].release=100;}
  g.ghosts[1].state=SP_GH_ROAM;g.ghosts[1].scared=0;g.ghosts[1].x=5;g.ghosts[1].y=13;g.ghosts[1].dir=SP_DIR_LEFT;g.ghosts[1].prog=0;
  g.pac.x=5;g.pac.y=13;g.pac.dir=g.pac.nextDir=SP_DIR_LEFT;g.pac.prog=0;g.events=0;
  updateGame(&g,0.02);
  assert(g.phase==SP_PHASE_DYING&&g.lives==life);assert(gameValid(&g));
  advance(&g,1.7,0.05);
  if(life>0){assert(g.phase==SP_PHASE_READY);advance(&g,1.4,0.05);assert(g.phase==SP_PHASE_PLAY);}
  else assert(g.phase==SP_PHASE_OVER);
 }
 int score=g.score,lives=g.lives;double anim=g.anim;
 updateGame(&g,0.05);updateGame(&g,0.05);
 assert(g.phase==SP_PHASE_OVER&&g.score==score&&g.lives==lives&&g.anim>anim);
 assert(gameValid(&g));
 /* Last dot clears the level, restores pellets and raises the level. */
 startPlaying(&g,32);g.pac.x=10;g.pac.y=17;g.pac.dir=g.pac.nextDir=SP_DIR_LEFT;g.pac.prog=0;g.events=0;
 memset(g.pellets,0,sizeof g.pellets);g.pellets[17][9]=1;g.dotsLeft=1;g.score=0;
 double speed1=spPacSpeed(&g);
 updateGame(&g,0.1);updateGame(&g,0.1);
 assert(g.pac.x==9&&g.dotsLeft==0&&g.score==10&&g.phase==SP_PHASE_LEVEL&&(g.events&SP_EV_LEVEL));
 assert(gameValid(&g));
 advance(&g,1.65,0.05);
 assert(g.phase==SP_PHASE_READY&&g.level==2&&g.dotsLeft==201&&g.dotsTotal==201&&gameValid(&g));
 assert(spPacSpeed(&g)>speed1&&spFrightDuration(&g)<8.0);
 advance(&g,1.4,0.05);
 assert(g.phase==SP_PHASE_PLAY);
 /* Extra life is awarded once at 10,000 points. */
 startPlaying(&g,33);g.score=0;int livesBefore=g.lives;g.events=0;
 spAddScore(&g,9990);assert(g.lives==livesBefore&&g.events==0);
 spAddScore(&g,10);assert(g.score==10000&&g.lives==livesBefore+1&&(g.events&SP_EV_EXTRA)&&g.extraAwarded);
 spAddScore(&g,100000);assert(g.lives==livesBefore+1);
 /* Frightened timer expiry calms roaming ghosts. */
 startPlaying(&g,34);g.frightTimer=0.1;g.ghosts[0].scared=1;g.ghosts[0].state=SP_GH_ROAM;g.ghosts[0].prog=0;g.ghosts[0].dir=SP_DIR_LEFT;
 updateGame(&g,0.05);updateGame(&g,0.06);
 assert(g.frightTimer==0&&g.ghosts[0].scared==0);
}
static void checkValidation(void){
 Game g;startPlaying(&g,41);assert(gameValid(&g));
 Game t=g;t.magic=0;assert(!gameValid(&t));
 t=g;t.rng=0;assert(!gameValid(&t));
 t=g;t.phase=77;assert(!gameValid(&t));
 t=g;t.lives=-1;assert(!gameValid(&t));
 t=g;t.level=0;assert(!gameValid(&t));
 t=g;t.score=-5;assert(!gameValid(&t));
 t=g;t.pellets[1][1]=3;assert(!gameValid(&t));
 t=g;t.pellets[1][1]=1;t.dotsLeft++;assert(!gameValid(&t));
 t=g;t.pac.x=0;t.pac.y=0;assert(!gameValid(&t));
 t=g;t.pac.prog=NAN;assert(!gameValid(&t));
 t=g;t.pac.dir=4;assert(!gameValid(&t));
 t=g;t.ghosts[0].state=99;assert(!gameValid(&t));
 t=g;t.ghosts[0].id=2;assert(!gameValid(&t));
 t=g;t.ghosts[0].prog=1.5;assert(!gameValid(&t));
 t=g;t.ghosts[0].x=0;t.ghosts[0].y=0;assert(!gameValid(&t));
 t=g;t.ghosts[1].scared=1;assert(!gameValid(&t));
 t=g;t.ghosts[1].state=SP_GH_ROAM;t.ghosts[1].x=7;t.ghosts[1].y=7;assert(!gameValid(&t));
 t=g;t.ghosts[1].release=NAN;assert(!gameValid(&t));
 t=g;t.frightTimer=99;assert(!gameValid(&t));
 t=g;t.modeTimer=100;assert(!gameValid(&t));
 t=g;t.frightChain=5;assert(!gameValid(&t));
 t=g;t.dotsLeft=-1;assert(!gameValid(&t));
 assert(!gameValid(NULL));
 /* Saved snapshot round-trip through raw bytes like the tweak does. */
 Game saved=g;uint8_t bytes[sizeof(Game)];memcpy(bytes,&saved,sizeof bytes);memset(&saved,0,sizeof saved);
 assert(!gameValid(&saved));memcpy(&saved,bytes,sizeof bytes);assert(gameValid(&saved));
}
static uint32_t testRnd(uint32_t *s){uint32_t x=*s;x^=x<<13;x^=x>>17;x^=x<<5;return *s=x;}
static void checkRandomPlay(void){
 unsigned long steps=0;int sawDying=0,sawOver=0,sawLevel=0,sawEaten=0,sawExit=0,sawHouse=0,sawPlay=0,sawPower=0,sawGhostEvent=0,sawExtra=0;
 for(uint32_t seed=1;seed<=220;seed++){
  Game g;gameNew(&g,seed*2654435761u+7u);
  uint32_t rng=seed*747796405u+2891336453u;
  for(int step=0;step<2600;step++){
   double dt=(step%3==0)?0.016:((step%3==1)?0.033:0.05);
   if(testRnd(&rng)%9==0)spPacTurn(&g,(int)(testRnd(&rng)%4));
   g.events=0;updateGame(&g,dt);steps++;
   if(!gameValid(&g)){fprintf(stderr,"invalid state at seed %u step %d phase %d\n",seed,step,g.phase);assert(0);}
   for(int i=0;i<4;i++)assert(isfinite(g.ghosts[i].prog)&&g.ghosts[i].prog>=0&&g.ghosts[i].prog<=1);
   assert(isfinite(g.pac.prog)&&g.pac.prog>=0&&g.pac.prog<=1);
   assert(g.pac.y>=0&&g.pac.y<SP_GH&&g.pac.x>=0&&g.pac.x<SP_GW);
   assert(g.score>=0&&g.lives>=0&&g.dotsLeft>=0&&g.dotsLeft<=g.dotsTotal);
   if(g.phase==SP_PHASE_PLAY)sawPlay=1;
   if(g.phase==SP_PHASE_DYING)sawDying=1;
   if(g.phase==SP_PHASE_OVER)sawOver=1;
   if(g.phase==SP_PHASE_LEVEL)sawLevel=1;
   if(g.events&SP_EV_POWER)sawPower=1;
   if(g.events&SP_EV_GHOST)sawGhostEvent=1;
   if(g.events&SP_EV_EXTRA)sawExtra=1;
   for(int i=0;i<4;i++){
    int s=g.ghosts[i].state;
    if(s==SP_GH_EATEN)sawEaten=1;
    if(s==SP_GH_EXIT)sawExit=1;
    if(s==SP_GH_HOUSE&&g.ghosts[i].release>0&&g.ghosts[i].release<10)sawHouse=1;
   }
   if(g.phase==SP_PHASE_OVER&&step>400)break;
  }
 }
 printf("  random play: %lu steps, play=%d dying=%d over=%d level=%d power=%d ghostEvent=%d eaten=%d exit=%d house=%d extra=%d\n",
   steps,sawPlay,sawDying,sawOver,sawLevel,sawPower,sawGhostEvent,sawEaten,sawExit,sawHouse,sawExtra);
 assert(sawPlay&&sawDying&&sawOver&&sawExit&&sawHouse);
}
int main(void){
 checkMaze();
 checkNewGame();
 checkMovement();
 checkPowerAndGhosts();
 checkLifecycle();
 checkValidation();
 checkRandomPlay();
 printf("PASS: symmetric 21x23 maze, 201 pellets, 4 ghosts, power chain, lives, levels, validation and randomized games.\n");
 return 0;
}
