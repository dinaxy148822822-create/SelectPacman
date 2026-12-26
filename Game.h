#ifndef SELECTPACMAN_GAME_H
#define SELECTPACMAN_GAME_H
#include <stdint.h>
#include <string.h>
#include <math.h>
#include <limits.h>
// Independent, asset-free maze game logic. Original layout and rules inspired by
// the golden age of arcades; no official artwork, sounds or code are included.
#define SP_GW 21
#define SP_GH 23
#define SP_GAME_MAGIC 0x5350434du /* "SPCM" */
#define SP_START_X 10
#define SP_START_Y 17
#define SP_DOOR_X 10
#define SP_DOOR_Y 8
#define SP_HOUSE_X 10
#define SP_HOUSE_Y 9
enum { SP_DIR_UP=0, SP_DIR_LEFT=1, SP_DIR_DOWN=2, SP_DIR_RIGHT=3 };
enum { SP_PHASE_READY=0, SP_PHASE_PLAY=1, SP_PHASE_DYING=2, SP_PHASE_LEVEL=3, SP_PHASE_OVER=4 };
enum { SP_GH_HOUSE=0, SP_GH_EXIT=1, SP_GH_ROAM=2, SP_GH_EATEN=3 };
enum { SP_MODE_SCATTER=0, SP_MODE_CHASE=1 };
enum { SP_EV_DOT=1u<<0, SP_EV_POWER=1u<<1, SP_EV_GHOST=1u<<2, SP_EV_DEATH=1u<<3,
       SP_EV_LEVEL=1u<<4, SP_EV_EXTRA=1u<<5, SP_EV_READY=1u<<6 };
// '#' wall, '.' dot, 'o' power pellet, '_' open corridor, '-' house door, 'H' house floor.
static const char spMaze[SP_GH][SP_GW+1] = {
 "#####################",
 "#.........#.........#",
 "#o###.###.#.###.###o#",
 "#...................#",
 "#.###.#.#####.#.###.#",
 "#.....#...#...#.....#",
 "#####.###_#_###.#####",
 "    #.#  ___  #.#    ",
 "#####.# ##-## #.#####",
 "......  #HHH#  ......",
 "#####.# #HHH# #.#####",
 "    #.# ##### #.#    ",
 "#####.# ##### #.#####",
 "#.........#.........#",
 "#.###.###.#.###.###.#",
 "#o..#.....#.....#..o#",
 "###.#.#.#####.#.#.###",
 "#.....#..._...#.....#",
 "#.###.#.#####.#.###.#",
 "#...................#",
 "#.###.###.#.###.###.#",
 "#o.................o#",
 "#####################"
};
static const int spDX[4] = {0,-1,0,1};
static const int spDY[4] = {-1,0,1,0};
typedef struct { int x,y,dir,nextDir; double prog; } SPPac;
typedef struct {
 int x,y,dir; double prog;
 int state,scared,id,spawnX,spawnY;
 double release;
} SPGhost;
typedef struct {
 uint32_t magic,rng;
 uint8_t pellets[SP_GH][SP_GW]; /* 0 none, 1 dot, 2 power */
 int dotsLeft,dotsTotal;
 SPPac pac;
 SPGhost ghosts[4];
 int score,lives,level,phase,mode;
 double modeTimer,frightTimer,stateTimer,anim;
 int frightChain,extraAwarded;
 unsigned events;
} Game;
static inline int spWrapX(int x){ while(x<0)x+=SP_GW; while(x>=SP_GW)x-=SP_GW; return x; }
static inline int spInBounds(int x,int y){ return x>=0&&x<SP_GW&&y>=0&&y<SP_GH; }
static inline char spRawTile(int x,int y){ if(y<0||y>=SP_GH)return '#'; x=spWrapX(x); return spMaze[y][x]; }
static inline int spPacWalkable(int x,int y){ char c=spRawTile(x,y); return c=='.'||c=='o'||c=='_'; }
static inline int spGhostWalkable(int x,int y,int canHouse){ char c=spRawTile(x,y); if(c=='.'||c=='o'||c=='_')return 1; return canHouse&&(c=='-'||c=='H'); }
static inline int spIsWall(int x,int y){ return spRawTile(x,y)=='#'; }
static inline uint32_t spRnd(Game *g){ uint32_t x=g->rng?g->rng:1u; x^=x<<13; x^=x>>17; x^=x<<5; g->rng=x; return x; }
static double spPacSpeed(const Game *g){ double s=5.4+(g->level-1)*0.20; return s>7.2?7.2:s; }
static double spGhostBaseSpeed(const Game *g){ double s=4.7+(g->level-1)*0.26; return s>6.9?6.9:s; }
static double spFrightDuration(const Game *g){ double t=8.0-(g->level-1)*0.55; return t<2.0?2.0:t; }
static double spGhostSpeed(const Game *g,const SPGhost *gh){
 if(gh->state==SP_GH_EATEN)return 10.0;
 if(gh->state==SP_GH_EXIT)return 4.2;
 double s=spGhostBaseSpeed(g);
 if(gh->scared){ s*=0.58; if(s>3.4)s=3.4; }
 else if(gh->y==9&&(gh->x<5||gh->x>15))s*=0.65; /* tunnel slowdown */
 return s;
}
static inline double spEntityX(int x,int dir,double prog){ return x+spDX[dir]*prog; }
static inline double spEntityY(int y,int dir,double prog){ return y+spDY[dir]*prog; }
static void spLoadPellets(Game *g){
 g->dotsLeft=0;
 for(int y=0;y<SP_GH;y++)for(int x=0;x<SP_GW;x++){
  char c=spMaze[y][x];uint8_t p=0;
  if(c=='.')p=1;else if(c=='o')p=2;
  g->pellets[y][x]=p;if(p)g->dotsLeft++;
 }
 g->dotsTotal=g->dotsLeft;
}
static int spExitDir(int x,int y){
 if(y>=10)return x<SP_DOOR_X?SP_DIR_RIGHT:(x>SP_DOOR_X?SP_DIR_LEFT:SP_DIR_UP);
 return SP_DIR_UP;
}
static void spResetActors(Game *g){
 SPPac *p=&g->pac;p->x=SP_START_X;p->y=SP_START_Y;p->dir=SP_DIR_LEFT;p->nextDir=SP_DIR_LEFT;p->prog=0;
 static const int spawnX[4]={10,10,9,11};
 static const int spawnY[4]={7,9,10,10};
 static const double delay[4]={0,1.2,4.0,7.5};
 for(int i=0;i<4;i++){
  SPGhost *gh=&g->ghosts[i];
  memset(gh,0,sizeof(*gh));
  gh->id=i;gh->spawnX=spawnX[i];gh->spawnY=spawnY[i];gh->x=spawnX[i];gh->y=spawnY[i];gh->prog=0;
  if(i==0){ gh->state=SP_GH_ROAM;gh->dir=SP_DIR_LEFT;gh->release=0; }
  else { gh->state=SP_GH_HOUSE;gh->dir=SP_DIR_UP;gh->release=delay[i]; }
 }
 g->mode=SP_MODE_SCATTER;g->modeTimer=5.0;g->frightTimer=0;g->frightChain=0;
}
static void gameNew(Game *g,uint32_t seed){
 memset(g,0,sizeof(*g));
 g->magic=SP_GAME_MAGIC;g->rng=seed?seed:0x9e3779b9u;
 g->lives=3;g->level=1;
 spLoadPellets(g);spResetActors(g);
 g->phase=SP_PHASE_READY;g->stateTimer=1.6;g->events=SP_EV_READY;
}
static void spAddScore(Game *g,int points){
 g->score+=points;
 if(g->score>=10000&&!g->extraAwarded){ g->extraAwarded=1;g->lives++;g->events|=SP_EV_EXTRA; }
}
static void spReverseGhost(SPGhost *gh){
 if(gh->prog>0.0){
  int d=gh->dir;gh->x=spWrapX(gh->x+spDX[d]);gh->y+=spDY[d];gh->prog=1.0-gh->prog;gh->dir=d^2;
 } else gh->dir^=2;
}
static void spEatAt(Game *g,int x,int y){
 uint8_t *cell=&g->pellets[y][x];
 if(*cell==1){ *cell=0;g->dotsLeft--;spAddScore(g,10);g->events|=SP_EV_DOT; }
 else if(*cell==2){
  *cell=0;g->dotsLeft--;spAddScore(g,50);g->events|=SP_EV_POWER;
  g->frightTimer=spFrightDuration(g);g->frightChain=0;
  for(int i=0;i<4;i++){ SPGhost *gh=&g->ghosts[i];if(gh->state==SP_GH_ROAM){ gh->scared=1;spReverseGhost(gh); } }
 }
}
static void spPacMove(Game *g,double dist){
 SPPac *p=&g->pac;int guard=0;
 while(dist>1e-9&&guard++<64){
  if(p->prog==0.0){
   if(spPacWalkable(p->x+spDX[p->nextDir],p->y+spDY[p->nextDir]))p->dir=p->nextDir;
   if(!spPacWalkable(p->x+spDX[p->dir],p->y+spDY[p->dir]))break;
  }
  double need=1.0-p->prog;
  if(dist<need){ p->prog+=dist;dist=0;break; }
  dist-=need;
  int nx=spWrapX(p->x+spDX[p->dir]),ny=p->y+spDY[p->dir];
  p->x=nx;p->y=ny;p->prog=0.0;
  spEatAt(g,nx,ny);
  if(g->dotsLeft==0)break;
  if(p->nextDir!=p->dir&&spPacWalkable(p->x+spDX[p->nextDir],p->y+spDY[p->nextDir]))p->dir=p->nextDir;
  if(!spPacWalkable(p->x+spDX[p->dir],p->y+spDY[p->dir]))break;
 }
}
static void spPacTurn(Game *g,int dir){
 if(dir<0||dir>3)return;
 if(g->phase!=SP_PHASE_PLAY&&g->phase!=SP_PHASE_READY)return;
 SPPac *p=&g->pac;
 if(g->phase==SP_PHASE_READY){
  p->nextDir=dir;
  if(spPacWalkable(p->x+spDX[dir],p->y+spDY[dir]))p->dir=dir;
  return;
 }
 if(dir==(p->dir^2)&&p->prog>0.0){
  int d=p->dir;p->x=spWrapX(p->x+spDX[d]);p->y+=spDY[d];p->prog=1.0-p->prog;p->dir=dir;p->nextDir=dir;return;
 }
 p->nextDir=dir;
 if(p->prog==0.0&&spPacWalkable(p->x+spDX[dir],p->y+spDY[dir]))p->dir=dir;
}
static void spGhostTarget(const Game *g,const SPGhost *gh,int *tx,int *ty){
 static const int cornerX[4]={SP_GW-2,1,SP_GW-2,1};
 static const int cornerY[4]={1,1,SP_GH-2,SP_GH-2};
 if(g->mode==SP_MODE_SCATTER){ *tx=cornerX[gh->id];*ty=cornerY[gh->id];return; }
 const SPPac *p=&g->pac;
 switch(gh->id){
  case 0: *tx=p->x;*ty=p->y;break;
  case 1: *tx=p->x+spDX[p->dir]*4;*ty=p->y+spDY[p->dir]*4;break;
  case 2: {
   int ax=p->x+spDX[p->dir]*2,ay=p->y+spDY[p->dir]*2;
   const SPGhost *b=&g->ghosts[0];
   *tx=ax+(ax-b->x);*ty=ay+(ay-b->y);break;
  }
  default: {
   double dx=gh->x-p->x,dy=gh->y-p->y;
   if(dx*dx+dy*dy>64.0){ *tx=p->x;*ty=p->y; } else { *tx=cornerX[3];*ty=cornerY[3]; }
   break;
  }
 }
}
static void spGhostChoose(Game *g,SPGhost *gh){
 int canHouse=(gh->state==SP_GH_EATEN);
 int rev=gh->dir^2,choices[4],n=0;
 static const int order[4]={SP_DIR_UP,SP_DIR_LEFT,SP_DIR_DOWN,SP_DIR_RIGHT};
 for(int k=0;k<4;k++){
  int d=order[k];if(d==rev)continue;
  if(spGhostWalkable(gh->x+spDX[d],gh->y+spDY[d],canHouse))choices[n++]=d;
 }
 if(!n){
  if(spGhostWalkable(gh->x+spDX[rev],gh->y+spDY[rev],canHouse))gh->dir=rev;
  return;
 }
 if(gh->scared&&gh->state==SP_GH_ROAM){ gh->dir=choices[spRnd(g)%(uint32_t)n];return; }
 int tx,ty;spGhostTarget(g,gh,&tx,&ty);
 int best=choices[0];int64_t bestD=INT64_MAX;
 for(int i=0;i<n;i++){
  int d=choices[i],nx=gh->x+spDX[d],ny=gh->y+spDY[d];
  int64_t ddx=nx-tx,ddy=ny-ty,dist=ddx*ddx+ddy*ddy;
  if(dist<bestD){ bestD=dist;best=d; }
 }
 gh->dir=best;
}
static void spGhostHomeDir(Game *g,SPGhost *gh){
 int dist[SP_GH][SP_GW];int qx[SP_GW*SP_GH],qy[SP_GW*SP_GH];
 for(int y=0;y<SP_GH;y++)for(int x=0;x<SP_GW;x++)dist[y][x]=-1;
 int head=0,tail=0;
 dist[SP_HOUSE_Y][SP_HOUSE_X]=0;qx[tail]=SP_HOUSE_X;qy[tail]=SP_HOUSE_Y;tail++;
 while(head<tail){
  int x=qx[head],y=qy[head];head++;
  for(int d=0;d<4;d++){
   int nx=spWrapX(x+spDX[d]),ny=y+spDY[d];
   if(!spInBounds(nx,ny)||dist[ny][nx]>=0||!spGhostWalkable(nx,ny,1))continue;
   dist[ny][nx]=dist[y][x]+1;qx[tail]=nx;qy[tail]=ny;tail++;
  }
 }
 int best=-1,bestD=INT_MAX;
 static const int order[4]={SP_DIR_UP,SP_DIR_LEFT,SP_DIR_DOWN,SP_DIR_RIGHT};
 for(int k=0;k<4;k++){
  int d=order[k],nx=spWrapX(gh->x+spDX[d]),ny=gh->y+spDY[d];
  if(!spInBounds(nx,ny)||!spGhostWalkable(nx,ny,1))continue;
  if(dist[ny][nx]>=0&&dist[ny][nx]<bestD){ bestD=dist[ny][nx];best=d; }
 }
 if(best>=0)gh->dir=best;
 (void)g;
}
static void spGhostMove(Game *g,SPGhost *gh,double dist){
 int guard=0;
 while(dist>1e-9&&guard++<64){
  if(gh->state==SP_GH_HOUSE)break;
  double need=1.0-gh->prog;
  if(dist<need){ gh->prog+=dist;dist=0;break; }
  dist-=need;
  int nx=spWrapX(gh->x+spDX[gh->dir]),ny=gh->y+spDY[gh->dir];
  gh->x=nx;gh->y=ny;gh->prog=0.0;
  if(gh->state==SP_GH_EXIT){
   if(nx==SP_DOOR_X&&ny==7){ gh->state=SP_GH_ROAM;if(g->frightTimer>0)gh->scared=1;spGhostChoose(g,gh); }
   else gh->dir=spExitDir(gh->x,gh->y);
  } else if(gh->state==SP_GH_EATEN){
   if(nx==SP_HOUSE_X&&ny==SP_HOUSE_Y){ gh->state=SP_GH_HOUSE;gh->scared=0;gh->release=0.9;gh->dir=SP_DIR_UP;break; }
   spGhostHomeDir(g,gh);
  } else {
   spGhostChoose(g,gh);
  }
 }
}
static int spCollide(const SPPac *p,const SPGhost *gh){
 if(gh->state==SP_GH_HOUSE||gh->state==SP_GH_EATEN)return 0;
 double dx=spEntityX(p->x,p->dir,p->prog)-spEntityX(gh->x,gh->dir,gh->prog);
 double dy=spEntityY(p->y,p->dir,p->prog)-spEntityY(gh->y,gh->dir,gh->prog);
 if(dx>SP_GW/2.0)dx-=SP_GW;if(dx<-SP_GW/2.0)dx+=SP_GW;
 return dx*dx+dy*dy<0.60;
}
static int spCollisions(Game *g){
 for(int i=0;i<4;i++){
  SPGhost *gh=&g->ghosts[i];
  if(!spCollide(&g->pac,gh))continue;
  if(gh->scared){
   int shift=g->frightChain<3?g->frightChain:3;
   spAddScore(g,200<<shift);
   if(g->frightChain<4)g->frightChain++;
   gh->state=SP_GH_EATEN;gh->scared=0;g->events|=SP_EV_GHOST;
  } else {
   if(g->lives>0)g->lives--;
   g->phase=SP_PHASE_DYING;g->stateTimer=1.6;g->events|=SP_EV_DEATH;
   return 1;
  }
 }
 return 0;
}
static void updateGame(Game *g,double dt){
 if(!(dt>0.0)||!isfinite(dt))return;
 if(dt>0.1)dt=0.1;
 g->anim+=dt;
 if(g->phase==SP_PHASE_READY){
  g->stateTimer-=dt;
  if(g->stateTimer<=0.0){ g->stateTimer=0.0;g->phase=SP_PHASE_PLAY; }
  return;
 }
 if(g->phase==SP_PHASE_DYING){
  g->stateTimer-=dt;
  if(g->stateTimer<=0.0){
   if(g->lives>0){ spResetActors(g);g->phase=SP_PHASE_READY;g->stateTimer=1.4;g->events|=SP_EV_READY; }
   else { g->phase=SP_PHASE_OVER;g->stateTimer=0.0; }
  }
  return;
 }
 if(g->phase==SP_PHASE_LEVEL){
  g->stateTimer-=dt;
  if(g->stateTimer<=0.0){
   g->level++;spLoadPellets(g);spResetActors(g);
   g->phase=SP_PHASE_READY;g->stateTimer=1.4;g->events|=SP_EV_READY;
  }
  return;
 }
 if(g->phase!=SP_PHASE_PLAY)return;
 if(g->frightTimer>0.0){
  g->frightTimer-=dt;
  if(g->frightTimer<=0.0){ g->frightTimer=0.0;for(int i=0;i<4;i++)g->ghosts[i].scared=0; }
 }
 g->modeTimer-=dt;
 if(g->modeTimer<=0.0){
  g->mode=g->mode==SP_MODE_SCATTER?SP_MODE_CHASE:SP_MODE_SCATTER;
  g->modeTimer=g->mode==SP_MODE_CHASE?20.0:5.0;
  for(int i=0;i<4;i++){ SPGhost *gh=&g->ghosts[i];if(gh->state==SP_GH_ROAM&&!gh->scared)spReverseGhost(gh); }
 }
 for(int i=0;i<4;i++){
  SPGhost *gh=&g->ghosts[i];
  if(gh->state==SP_GH_HOUSE){
   gh->release-=dt;
   if(gh->release<=0.0){ gh->release=0;gh->state=SP_GH_EXIT;gh->dir=spExitDir(gh->x,gh->y);gh->prog=0.0; }
  }
 }
 spPacMove(g,spPacSpeed(g)*dt);
 if(g->dotsLeft==0){ g->phase=SP_PHASE_LEVEL;g->stateTimer=1.6;g->events|=SP_EV_LEVEL;return; }
 for(int i=0;i<4;i++){
  SPGhost *gh=&g->ghosts[i];
  if(gh->state!=SP_GH_HOUSE)spGhostMove(g,gh,spGhostSpeed(g,gh)*dt);
 }
 spCollisions(g);
}
static int gameValid(const Game *g){
 if(!g||g->magic!=SP_GAME_MAGIC||g->rng==0)return 0;
 if(g->phase<SP_PHASE_READY||g->phase>SP_PHASE_OVER)return 0;
 if(g->lives<0||g->lives>99||g->level<1||g->level>999||g->score<0||g->score>99999999)return 0;
 if(g->mode!=SP_MODE_SCATTER&&g->mode!=SP_MODE_CHASE)return 0;
 if(!isfinite(g->modeTimer)||g->modeTimer<-1.0||g->modeTimer>30.0)return 0;
 if(!isfinite(g->frightTimer)||g->frightTimer<0.0||g->frightTimer>15.0)return 0;
 if(!isfinite(g->stateTimer)||g->stateTimer<-1.0||g->stateTimer>10.0)return 0;
 if(!isfinite(g->anim)||g->anim<0.0||g->anim>1e9)return 0;
 if(g->frightChain<0||g->frightChain>4||g->extraAwarded<0||g->extraAwarded>1)return 0;
 int dots=0;
 for(int y=0;y<SP_GH;y++)for(int x=0;x<SP_GW;x++){
  uint8_t p=g->pellets[y][x];if(p>2)return 0;if(p)dots++;
 }
 if(dots!=g->dotsLeft||g->dotsLeft<0||g->dotsTotal<=0||g->dotsLeft>g->dotsTotal)return 0;
 if(g->pac.x<0||g->pac.x>=SP_GW||g->pac.y<0||g->pac.y>=SP_GH)return 0;
 if(!spPacWalkable(g->pac.x,g->pac.y))return 0;
 if(g->pac.dir<0||g->pac.dir>3||g->pac.nextDir<0||g->pac.nextDir>3)return 0;
 if(!isfinite(g->pac.prog)||g->pac.prog<0.0||g->pac.prog>1.0)return 0;
 for(int i=0;i<4;i++){
  const SPGhost *gh=&g->ghosts[i];
  if(gh->id!=i)return 0;
  if(gh->state<SP_GH_HOUSE||gh->state>SP_GH_EATEN)return 0;
  if(gh->scared<0||gh->scared>1)return 0;
  if(gh->scared&&gh->state!=SP_GH_ROAM)return 0;
  if(gh->dir<0||gh->dir>3)return 0;
  if(!isfinite(gh->prog)||gh->prog<0.0||gh->prog>1.0)return 0;
  if(!isfinite(gh->release)||gh->release<-1.0||gh->release>100.0)return 0;
  if(gh->x<0||gh->x>=SP_GW||gh->y<0||gh->y>=SP_GH)return 0;
  int canHouse=(gh->state==SP_GH_HOUSE||gh->state==SP_GH_EXIT||gh->state==SP_GH_EATEN);
  if(!spGhostWalkable(gh->x,gh->y,canHouse))return 0;
  if(gh->state==SP_GH_HOUSE&&spRawTile(gh->x,gh->y)!='H')return 0;
 }
 return 1;
}
#endif
