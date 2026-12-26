#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>
#import "Game.h"
#import "IntroColors.h"
#import "TriggerWords.h"
#import "SPAudio.h"
#include <stdlib.h>
#include <math.h>

static UIWindow *gameWindow;
static __weak UIWindow *previousWindow;
static NSTimeInterval lastClose;

// Seven-color palette for the per-letter intro shimmer; drawn procedurally.
static UIColor *SPIntroTint(int n) {
 static NSArray<UIColor *> *colors; static dispatch_once_t once;
 dispatch_once(&once, ^{ colors=@[[UIColor colorWithRed:.24 green:.80 blue:.90 alpha:1], [UIColor colorWithRed:.95 green:.79 blue:.28 alpha:1], [UIColor colorWithRed:.69 green:.50 blue:.91 alpha:1], [UIColor colorWithRed:.37 green:.79 blue:.58 alpha:1], [UIColor colorWithRed:.93 green:.43 blue:.47 alpha:1], [UIColor colorWithRed:.33 green:.59 blue:.94 alpha:1], [UIColor colorWithRed:.96 green:.62 blue:.32 alpha:1]]; });
 return colors[((n%7)+7)%7];
}
// Custom original 5x7 bitmaps for captions, score and board messages.
static void PixelText(NSString *text,CGPoint origin,CGFloat scale,UIColor *color) {
 static NSDictionary *glyphs;static dispatch_once_t once;dispatch_once(&once,^{glyphs=@{@"0":@"01110100011001110101110011000101110",
 @"1":@"00100011000010000100001000010001110",
 @"2":@"01110100010000100010001000100011111",
 @"3":@"11110000010000101110000010000111110",
 @"4":@"00010001100101010010111110001000010",
 @"5":@"11111100001000011110000010000111110",
 @"6":@"01110100001000011110100011000101110",
 @"7":@"11111000010001000100010000100001000",
 @"8":@"01110100011000101110100011000101110",
 @"9":@"01110100011000101111000010000101110",
 @"A":@"01110100011000111111100011000110001",
 @"B":@"11110100011000111110100011000111110",
 @"C":@"01111100001000010000100001000001111",
 @"D":@"11110100011000110001100011000111110",
 @"E":@"11111100001000011110100001000011111",
 @"F":@"11111100001000011110100001000010000",
 @"G":@"01111100001000010111100011000101110",
 @"H":@"10001100011000111111100011000110001",
 @"I":@"11111001000010000100001000010011111",
 @"J":@"00100001000010000100001001010001100",
 @"K":@"10001100101010011000101001001010001",
 @"L":@"10000100001000010000100001000011111",
 @"M":@"10001110111010110101100011000110001",
 @"N":@"10001110011100110101100111001110001",
 @"O":@"01110100011000110001100011000101110",
 @"P":@"11110100011000111110100001000010000",
 @"Q":@"01110100011000110001101011001001101",
 @"R":@"11110100011000111110101001001010001",
 @"S":@"01111100001000001110000010000111110",
 @"T":@"11111001000010000100001000010000100",
 @"U":@"10001100011000110001100011000101110",
 @"V":@"10001100011000110001100010101000100",
 @"W":@"10001100011000110101101011010101010",
 @"X":@"10001100010101000100010101000110001",
 @"Y":@"10001100010101000100001000010000100",
 @"Z":@"11111000010001000100010001000011111",
 @"-":@"00000000000000001110000000000000000",
 @"!":@"00100001000010000100001000000000100",
 @".":@"00000000000000000000000000000000100",
 @":":@"00000001000010000000001000010000000",
 @"?":@"01110100010000100010001000000000100"};});
 [color setFill];for(NSUInteger n=0;n<text.length;n++){
  NSString *glyph=glyphs[[text substringWithRange:NSMakeRange(n,1)]];if(!glyph)continue;
  for(int y=0;y<7;y++)for(int x=0;x<5;x++)if([glyph characterAtIndex:y*5+x]=='1')UIRectFill(CGRectMake(origin.x+(n*6+x)*scale,origin.y+y*scale,scale,scale));
 }
}
static void SPCenterText(NSString *text,CGFloat centerX,CGFloat y,CGFloat scale,UIColor *color) {
 CGFloat width=(text.length*6-1)*scale;PixelText(text,CGPointMake(round(centerX-width/2),round(y)),scale,color);
}
static void RetroPanel(CGRect rect) {
 [[UIColor colorWithRed:.28 green:.40 blue:.64 alpha:1] setFill];UIRectFill(rect);
 [[UIColor colorWithRed:.78 green:.84 blue:.96 alpha:1] setFill];UIRectFill(CGRectInset(rect,1,1));
 [[UIColor colorWithRed:.055 green:.075 blue:.14 alpha:1] setFill];UIRectFill(CGRectInset(rect,3,3));
}
@interface SPHud : UIView {
 int _shownScore,_shownBest,_shownLevel,_shownLives;BOOL _hasShown;
}
@property(nonatomic,assign) Game *game;
@property(nonatomic,assign) int best;
- (void)updateBest:(int)best;
@end
@implementation SPHud
// Redraw only when a displayed value changes, not on every animation frame.
- (void)updateBest:(int)best {
 self.best=best;Game *g=self.game;if(!g)return;
 if(_hasShown&&_shownScore==g->score&&_shownBest==best&&_shownLevel==g->level&&_shownLives==g->lives)return;
 _hasShown=YES;_shownScore=g->score;_shownBest=best;_shownLevel=g->level;_shownLives=g->lives;[self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
 if(!self.game)return;RetroPanel(self.bounds);
 NSArray *titles=@[@"SCORE",@"BEST",@"LEVEL",@"LIVES"];
 NSArray *values=@[[NSString stringWithFormat:@"%06d",self.game->score],[NSString stringWithFormat:@"%06d",self.best],[NSString stringWithFormat:@"%02d",self.game->level],[NSString stringWithFormat:@"%d",self.game->lives]];
 CGFloat colW=(self.bounds.size.width-12)/4.0;
 for(int i=0;i<4;i++){
  CGFloat x=round(6+i*colW)+2;
  NSString *title=titles[i];CGFloat ts=MIN(2.0,(colW-8)/MAX(1.0,(title.length*6-1.0)));ts=ts>=1.0?floor(ts*2)/2:1.0;
  PixelText(title,CGPointMake(x,8),ts,[UIColor colorWithRed:.62 green:.76 blue:1 alpha:1]);
  NSString *value=values[i];CGFloat vs=MIN(2.0,(colW-8)/MAX(1.0,(value.length*6-1.0)));vs=vs>=1.0?floor(vs*2)/2:1.0;
  PixelText(value,CGPointMake(x,28),vs,UIColor.whiteColor);
 }
 (void)rect;
}
@end
static void SPDrawGhost(CGContextRef c,const SPGhost *gh,CGFloat cx,CGFloat cy,CGFloat s,double anim,double fright) {
 CGFloat r=s*.42;
 BOOL scared=gh->state==SP_GH_ROAM&&gh->scared;
 BOOL eaten=gh->state==SP_GH_EATEN;
 CGContextSaveGState(c);
 if(!eaten){
  UIColor *body=nil;
  if(scared){
   BOOL flash=fright>0.0&&fright<=2.0&&fmod(anim*8.0,1.0)<.5;
   body=flash?[UIColor colorWithWhite:.96 alpha:1]:[UIColor colorWithRed:.16 green:.26 blue:.93 alpha:1];
  } else {
   switch(gh->id){
    case 0: body=[UIColor colorWithRed:.94 green:.20 blue:.22 alpha:1];break;
    case 1: body=[UIColor colorWithRed:1.0 green:.56 blue:.76 alpha:1];break;
    case 2: body=[UIColor colorWithRed:.22 green:.86 blue:.96 alpha:1];break;
    default: body=[UIColor colorWithRed:1.0 green:.62 blue:.20 alpha:1];break;
   }
  }
  CGFloat radius=r*.90,bottom=cy+r*.74;
  CGMutablePathRef path=CGPathCreateMutable();
  CGPathMoveToPoint(path,NULL,cx-radius,bottom);
  CGPathAddLineToPoint(path,NULL,cx-radius,cy);
  CGPathAddArc(path,NULL,cx,cy,radius,M_PI,2*M_PI,0);
  CGPathAddLineToPoint(path,NULL,cx+radius,bottom);
  CGFloat hump=radius*2.0/3.0;
  for(int k=0;k<3;k++){
   CGFloat x0=cx+radius-k*hump,x1=x0-hump;
   CGPathAddQuadCurveToPoint(path,NULL,x1,bottom,(x0+x1)/2,bottom+radius*.34);
  }
  CGPathCloseSubpath(path);[body setFill];CGContextAddPath(c,path);CGContextFillPath(c);CGPathRelease(path);
 }
 CGFloat ey=cy-r*.10;
 for(int k=-1;k<=1;k+=2){
  CGRect eye=CGRectMake(cx+k*r*.38-r*.26,ey-r*.30,r*.52,r*.58);
  [[UIColor whiteColor] setFill];CGContextFillEllipseInRect(c,eye);
  CGFloat lx=cx+k*r*.38+spDX[gh->dir]*r*.13-r*.14;
  CGFloat ly=ey+spDY[gh->dir]*r*.13-r*.15;
  [[UIColor colorWithRed:.05 green:.07 blue:.22 alpha:1] setFill];
  CGContextFillEllipseInRect(c,CGRectMake(lx,ly,r*.28,r*.30));
 }
 if(scared&&!eaten){
  [[UIColor colorWithWhite:.96 alpha:1] setStroke];CGContextSetLineWidth(c,MAX(1.0,r*.15));
  CGContextBeginPath(c);CGContextMoveToPoint(c,cx-r*.55,cy+r*.34);
  for(int k=0;k<4;k++)CGContextAddLineToPoint(c,cx-r*.55+(k+1)*r*.275,cy+r*.34+((k%2)?-r*.16:r*.16));
  CGContextStrokePath(c);
 }
 CGContextRestoreGState(c);
}
@interface SPBoard : UIView {
 UIImage *_mazeImage;
 CGSize _mazeImageSize;
}
@property(nonatomic,assign) Game *game;
@end
static void SPBoardGeom(CGSize size,CGFloat *sOut,CGFloat *oxOut,CGFloat *oyOut) {
 CGFloat s=floor(MIN((size.width-4)/SP_GW,(size.height-4)/SP_GH)*2)/2;
 if(s<2)s=2;
 *sOut=s;*oxOut=round((size.width-s*SP_GW)/2);*oyOut=round((size.height-s*SP_GH)/2);
}
@implementation SPBoard
// Walls, house, door and bevelled field never change: render them once per size.
- (UIImage *)mazeImageForSize:(CGSize)size {
 CGFloat s,ox,oy;SPBoardGeom(size,&s,&ox,&oy);
 UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.opaque=NO;
 UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
 return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context){
  CGContextRef c=context.CGContext;
  CGRect field=CGRectMake(ox-2,oy-2,s*SP_GW+4,s*SP_GH+4);
  RetroPanel(field);
  [[UIColor colorWithRed:.028 green:.035 blue:.085 alpha:1] setFill];UIRectFill(CGRectInset(field,2,2));
  for(int y=0;y<SP_GH;y++)for(int x=0;x<SP_GW;x++){
   char tile=spMaze[y][x];
   if(tile=='#'){
    CGRect w=CGRectMake(ox+x*s+.5,oy+y*s+.5,s-1,s-1);
    [[UIColor colorWithRed:.07 green:.14 blue:.42 alpha:1] setFill];UIRectFill(w);
    [[UIColor colorWithRed:.24 green:.48 blue:1 alpha:.95] setStroke];CGContextSetLineWidth(c,MAX(1.0,s*.07));
    CGContextStrokeRect(c,CGRectInset(w,1.2,1.2));
   } else if(tile=='-'){
    [[UIColor colorWithRed:1 green:.62 blue:.85 alpha:.9] setFill];UIRectFill(CGRectMake(ox+x*s+s*.04,oy+y*s+s*.38,s*.92,s*.18));
   } else if(tile=='H'){
    [[UIColor colorWithRed:.22 green:.10 blue:.28 alpha:.55] setFill];UIRectFill(CGRectMake(ox+x*s+s*.22,oy+y*s+s*.22,s*.56,s*.56));
   }
  }
 }];
}
- (void)drawRect:(CGRect)rect {
 Game *g=self.game;if(!g)return;
 CGSize size=self.bounds.size;if(size.width<4||size.height<4)return;
 CGContextRef c=UIGraphicsGetCurrentContext();
 if(!_mazeImage||!CGSizeEqualToSize(_mazeImageSize,size)){_mazeImage=[self mazeImageForSize:size];_mazeImageSize=size;}
 [_mazeImage drawInRect:self.bounds];
 CGFloat s,ox,oy;SPBoardGeom(size,&s,&ox,&oy);
 for(int y=0;y<SP_GH;y++)for(int x=0;x<SP_GW;x++){
  uint8_t pellet=g->pellets[y][x];
  if(pellet==1){
   CGFloat r=MAX(1.2,s*.11);
   [[UIColor colorWithRed:1 green:.86 blue:.60 alpha:1] setFill];
   CGContextFillEllipseInRect(c,CGRectMake(ox+(x+.5)*s-r,oy+(y+.5)*s-r,r*2,r*2));
  } else if(pellet==2){
   CGFloat pulse=.28+.06*sin(g->anim*7.0),r=s*pulse,pcx=ox+(x+.5)*s,pcy=oy+(y+.5)*s;
   [[UIColor colorWithRed:1 green:.88 blue:.55 alpha:.26] setFill];
   CGContextFillEllipseInRect(c,CGRectMake(pcx-r*1.9,pcy-r*1.9,r*3.8,r*3.8));
   [[UIColor colorWithRed:1 green:.93 blue:.70 alpha:1] setFill];
   CGContextFillEllipseInRect(c,CGRectMake(pcx-r,pcy-r,r*2,r*2));
  }
 }
 for(int i=0;i<4;i++){
  const SPGhost *gh=&g->ghosts[i];
  CGFloat gx=ox+(spEntityX(gh->x,gh->dir,gh->prog)+.5)*s,gy=oy+(spEntityY(gh->y,gh->dir,gh->prog)+.5)*s;
  SPDrawGhost(c,gh,gx,gy,s,g->anim,g->frightTimer);
 }
 if(g->phase!=SP_PHASE_OVER){
  const SPPac *p=&g->pac;
  static const double facing[4]={-M_PI_2,M_PI,M_PI_2,0};
  CGFloat px=ox+(spEntityX(p->x,p->dir,p->prog)+.5)*s,py=oy+(spEntityY(p->y,p->dir,p->prog)+.5)*s;
  CGFloat pacR=s*.42;double mouth=.07+.60*fabs(sin(g->anim*9.5));double angle=facing[p->dir];
  if(g->phase==SP_PHASE_DYING){
   double t=1.0-fmax(0.0,fmin(1.0,g->stateTimer/1.6));
   pacR*=1.0-.35*t;mouth=fmin(M_PI,.25+t*M_PI*1.05);
  }
  [[UIColor colorWithRed:1 green:.86 blue:.16 alpha:1] setFill];
  CGMutablePathRef path=CGPathCreateMutable();
  CGPathMoveToPoint(path,NULL,px,py);
  CGPathAddArc(path,NULL,px,py,pacR,angle+mouth,angle+2*M_PI-mouth,0);
  CGPathCloseSubpath(path);CGContextAddPath(c,path);CGContextFillPath(c);CGPathRelease(path);
 }
 CGFloat mid=ox+SP_GW*s/2.0;
 if(g->phase==SP_PHASE_READY)SPCenterText(@"READY!",mid,oy+SP_GH*s/2.0-11,3,[UIColor colorWithRed:1 green:.88 blue:.25 alpha:1]);
 else if(g->phase==SP_PHASE_OVER){
  SPCenterText(@"GAME OVER",mid,oy+SP_GH*s/2.0-27,3,[UIColor colorWithRed:1 green:.42 blue:.42 alpha:1]);
  SPCenterText(@"RESET",mid,oy+SP_GH*s/2.0+12,2,[UIColor colorWithRed:.80 green:.86 blue:1 alpha:1]);
 } else if(g->phase==SP_PHASE_LEVEL)SPCenterText([NSString stringWithFormat:@"LEVEL %d",g->level],mid,oy+SP_GH*s/2.0-7,2,[UIColor colorWithRed:.55 green:.95 blue:1 alpha:1]);
 (void)rect;
}
@end
// Custom, bevelled arcade keys with original pixel captions and vector arrows.
static CGRect SPDrawBevelKey(CGRect r,BOOL pressed,UIColor *base) {
 CGFloat b=pressed?1.0:3.0,dy=pressed?2.0:0.0;
 CGRect body=CGRectOffset(r,0,dy);
 [base setFill];UIRectFill(body);
 [[UIColor colorWithWhite:1 alpha:.36] setFill];
 UIRectFill(CGRectMake(body.origin.x,body.origin.y,body.size.width,b));
 UIRectFill(CGRectMake(body.origin.x,body.origin.y,b,body.size.height));
 [[UIColor colorWithWhite:0 alpha:.55] setFill];
 UIRectFill(CGRectMake(body.origin.x,CGRectGetMaxY(body)-b,body.size.width,b));
 UIRectFill(CGRectMake(CGRectGetMaxX(body)-b,body.origin.y,b,body.size.height));
 return body;
}
// A crisp chevron arrow drawn pointing up, then rotated for the other directions.
static void SPDrawArrow(CGContextRef c,int dir,CGFloat cx,CGFloat cy,CGFloat w,CGFloat h) {
 static const double angles[4]={0.0,-M_PI_2,M_PI,M_PI_2};
 CGContextSaveGState(c);
 CGContextTranslateCTM(c,cx,cy);
 CGContextRotateCTM(c,angles[dir&3]);
 CGMutablePathRef path=CGPathCreateMutable();
 CGPathMoveToPoint(path,NULL,0,-h*.50);
 CGPathAddLineToPoint(path,NULL,w*.50,h*.50);
 CGPathAddLineToPoint(path,NULL,w*.17,h*.50);
 CGPathAddLineToPoint(path,NULL,0,h*.17);
 CGPathAddLineToPoint(path,NULL,-w*.17,h*.50);
 CGPathAddLineToPoint(path,NULL,-w*.50,h*.50);
 CGPathCloseSubpath(path);
 [[UIColor whiteColor] setFill];CGContextAddPath(c,path);CGContextFillPath(c);CGPathRelease(path);
 CGContextRestoreGState(c);
}
@interface SPControl : UIButton
@property(nonatomic,copy) NSString *caption;
@property(nonatomic,assign) BOOL utility;
@property(nonatomic,assign) BOOL prominent;
@property(nonatomic,copy) void (^activation)(void);
- (void)activate;
@end
@implementation SPControl
- (void)activate {if(self.activation)self.activation();}
- (void)setHighlighted:(BOOL)value {[super setHighlighted:value];[self setNeedsDisplay];}
// Forgiving hit area: taps slightly outside the visual key still land on it.
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
 return CGRectContainsPoint(CGRectInset(self.bounds,-4,-6),point);
}
- (void)drawRect:(CGRect)r {
 UIColor *base=self.prominent?[UIColor colorWithRed:.12 green:.28 blue:.64 alpha:1]:[UIColor colorWithRed:.14 green:.19 blue:.31 alpha:1];
 CGRect body=SPDrawBevelKey(self.bounds,self.highlighted,base);
 NSString *caption=self.caption?:@"";
 CGFloat scale=MIN((self.utility?2.0:3.0),(body.size.width-10)/MAX(1.0,(caption.length*6-1.0)));
 scale=scale>=1.0?floor(scale*2)/2:1.0;
 CGFloat textWidth=(caption.length*6-1)*scale;
 PixelText(caption,CGPointMake(round(CGRectGetMidX(body)-textWidth/2),round(CGRectGetMidY(body)-7*scale/2)),scale,UIColor.whiteColor);
 (void)r;
}
@end
// One-piece D-pad: every point resolves to the nearest arrow and sliding the
// finger switches direction immediately without lifting. No gaps to miss.
@interface SPDPad : UIView {
 int _activeDirection;
 int _lastDirection;
}
@property(nonatomic,copy) void (^onDirection)(int dir);
@property(nonatomic,assign,readonly) int activeDirection;
- (void)cancelDirection;
@end
static void SPDPadLayout(CGRect bounds,CGRect keys[4],CGRect *hub) {
 CGFloat gap=8.0;
 CGFloat colW=(bounds.size.width-2*gap)/3.0,rowH=(bounds.size.height-2*gap)/3.0;
 CGFloat ox=bounds.origin.x+round((bounds.size.width-(colW*3+2*gap))/2.0);
 CGFloat oy=bounds.origin.y+round((bounds.size.height-(rowH*3+2*gap))/2.0);
 keys[SP_DIR_UP]=CGRectMake(ox+colW+gap,oy,colW,rowH);
 keys[SP_DIR_LEFT]=CGRectMake(ox,oy+rowH+gap,colW,rowH);
 keys[SP_DIR_DOWN]=CGRectMake(ox+colW+gap,oy+2*(rowH+gap),colW,rowH);
 keys[SP_DIR_RIGHT]=CGRectMake(ox+2*(colW+gap),oy+rowH+gap,colW,rowH);
 if(hub)*hub=CGRectMake(ox+colW+gap,oy+rowH+gap,colW,rowH);
}
@implementation SPDPad
@synthesize activeDirection=_activeDirection;
- (instancetype)init {
 if((self=[super init])){
  self.backgroundColor=UIColor.clearColor;self.opaque=NO;self.multipleTouchEnabled=NO;self.exclusiveTouch=YES;self.contentMode=UIViewContentModeRedraw;
  _activeDirection=-1;_lastDirection=SP_DIR_UP;
  self.isAccessibilityElement=YES;self.accessibilityLabel=@"Крестовина управления";self.accessibilityHint=@"Коснитесь стрелки или проведите пальцем, не отпуская";
  self.accessibilityTraits=UIAccessibilityTraitAllowsDirectInteraction;
  self.accessibilityCustomActions=@[
   [[UIAccessibilityCustomAction alloc] initWithName:@"Вверх" target:self selector:@selector(accessibilityUp)],
   [[UIAccessibilityCustomAction alloc] initWithName:@"Влево" target:self selector:@selector(accessibilityLeft)],
   [[UIAccessibilityCustomAction alloc] initWithName:@"Вниз" target:self selector:@selector(accessibilityDown)],
   [[UIAccessibilityCustomAction alloc] initWithName:@"Вправо" target:self selector:@selector(accessibilityRight)]];
 }
 return self;
}
- (void)emit:(int)dir {
 if(dir<0||dir>3||dir==_activeDirection)return;
 _activeDirection=dir;_lastDirection=dir;[self setNeedsDisplay];
 if(self.onDirection)self.onDirection(dir);
}
- (void)cancelDirection {if(_activeDirection!=-1){_activeDirection=-1;[self setNeedsDisplay];}}
- (int)directionForPoint:(CGPoint)p {
 if(self.bounds.size.width<=16.0||self.bounds.size.height<=16.0)return -1;
 CGRect keys[4],hub;SPDPadLayout(self.bounds,keys,&hub);
 if(CGRectContainsPoint(CGRectInset(hub,-2.0,-2.0),p))return -1;
 int best=-1;CGFloat bestDistance=CGFLOAT_MAX;
 for(int d=0;d<4;d++){
  CGRect r=keys[d];
  CGFloat dx=MAX(MAX(CGRectGetMinX(r)-p.x,p.x-CGRectGetMaxX(r)),0.0);
  CGFloat dy=MAX(MAX(CGRectGetMinY(r)-p.y,p.y-CGRectGetMaxY(r)),0.0);
  CGFloat dist=dx*dx+dy*dy;
  if(dist<bestDistance){bestDistance=dist;best=d;}
 }
 return best;
}
- (void)trackTouch:(UITouch *)touch {
 if(!touch)return;
 int dir=[self directionForPoint:[touch locationInView:self]];
 if(dir<0)[self cancelDirection];else [self emit:dir];
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {[self trackTouch:touches.anyObject];}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {[self trackTouch:touches.anyObject];}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {[self cancelDirection];}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {[self cancelDirection];}
- (BOOL)accessibilityFire:(int)dir {if(self.onDirection)self.onDirection(dir);return YES;}
- (BOOL)accessibilityUp {return [self accessibilityFire:SP_DIR_UP];}
- (BOOL)accessibilityLeft {return [self accessibilityFire:SP_DIR_LEFT];}
- (BOOL)accessibilityDown {return [self accessibilityFire:SP_DIR_DOWN];}
- (BOOL)accessibilityRight {return [self accessibilityFire:SP_DIR_RIGHT];}
- (void)drawRect:(CGRect)rect {
 CGContextRef c=UIGraphicsGetCurrentContext();if(!c)return;
 CGRect keys[4],hub;SPDPadLayout(self.bounds,keys,&hub);
 UIColor *base=[UIColor colorWithRed:.14 green:.19 blue:.31 alpha:1];
 for(int d=0;d<4;d++){
  BOOL pressed=(self.activeDirection==d);
  CGRect body=SPDrawBevelKey(keys[d],pressed,pressed?[UIColor colorWithRed:.17 green:.34 blue:.70 alpha:1]:base);
  CGFloat arrowW=MIN(body.size.width*.30,30.0),arrowH=MIN(body.size.height*.46,24.0);
  SPDrawArrow(c,d,CGRectGetMidX(body),CGRectGetMidY(body)+.5,arrowW,arrowH);
 }
 (void)rect;
 // Central hub: a dark rounded well with a small Pac-Man that turns with input.
 CGRect well=CGRectInset(hub,12,8);
 if(well.size.width>12&&well.size.height>12){
  UIBezierPath *outline=[UIBezierPath bezierPathWithRoundedRect:well cornerRadius:MIN(well.size.width,well.size.height)*.28];
  [[UIColor colorWithRed:.07 green:.10 blue:.19 alpha:1] setFill];[outline fill];
  [[UIColor colorWithRed:.22 green:.32 blue:.54 alpha:.85] setStroke];outline.lineWidth=1.5;[outline stroke];
  int facingDir=self.activeDirection>=0?self.activeDirection:_lastDirection;
  static const double facing[4]={-M_PI_2,M_PI,M_PI_2,0};
  CGFloat r=MIN(well.size.width,well.size.height)*.26;if(r<3)r=3;
  CGFloat cx=CGRectGetMidX(well),cy=CGRectGetMidY(well);
  double mouth=self.activeDirection>=0?.62:.32;
  [[UIColor colorWithRed:1 green:.84 blue:.20 alpha:(self.activeDirection>=0?1.0:.62)] setFill];
  CGMutablePathRef path=CGPathCreateMutable();
  CGPathMoveToPoint(path,NULL,cx,cy);
  CGPathAddArc(path,NULL,cx,cy,r,facing[facingDir]+mouth,facing[facingDir]+2*M_PI-mouth,0);
  CGPathCloseSubpath(path);CGContextAddPath(c,path);CGContextFillPath(c);CGPathRelease(path);
 }
}
@end
@interface SPGameController : UIViewController {
 Game _game; BOOL _paused; double _lastTick; double _accumulator; int _best; BOOL _appeared; BOOL _closing; BOOL _entryRunning; BOOL _introColorsActive; double _introColorsStarted;
}
@property(nonatomic,strong) CADisplayLink *link;
@property(nonatomic,strong) SPAudio *audio;
@property(nonatomic,strong) SPControl *soundButton;
@property(nonatomic,strong) UIStackView *surface;
@property(nonatomic,strong) UIButton *pauseButton;
@property(nonatomic,strong) SPBoard *board;
@property(nonatomic,strong) SPHud *stats;
@property(nonatomic,strong) SPDPad *dpad;
@property(nonatomic,strong) NSLayoutConstraint *dpadHeight;
@property(nonatomic,strong) UILabel *logo;
@property(nonatomic,strong) UILabel *introWord;
@property(nonatomic,strong) UIFont *entryFont;
@property(nonatomic,copy) NSAttributedString *introLogoOriginal;
@property(nonatomic,copy) NSAttributedString *introWordOriginal;
@property(nonatomic,copy) NSString *entryWord;
@property(nonatomic,strong) UIImage *entryImage;
@property(nonatomic,assign) CGRect entryRect;
@property(nonatomic,strong) UILabel *status;
@end
@implementation SPGameController
- (void)viewDidLoad {
 [super viewDidLoad]; __weak typeof(self) weakSelf=self; self.view.backgroundColor=[UIColor colorWithWhite:.075 alpha:1];
 self.audio=[SPAudio new];
 _lastTick=CACurrentMediaTime();
 NSUserDefaults *d=NSUserDefaults.standardUserDefaults;NSData *save=[d dataForKey:@"SelectPacman.state.v1"];
 BOOL valid=NO;
 if(save.length==sizeof(Game)){
  Game temp;[save getBytes:&temp length:sizeof temp];valid=gameValid(&temp);
  if(valid){_game=temp;_game.events=0;}
 }
 if(!valid)gameNew(&_game,arc4random());
 _paused=valid&&_game.phase!=SP_PHASE_OVER;
 _best=(int)[d integerForKey:@"SelectPacman.best.v1"];if(_best<0)_best=0;
 UIScrollView *scroll=[[UIScrollView alloc]init];scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.delaysContentTouches=NO;scroll.canCancelContentTouches=NO;scroll.bounces=NO;scroll.alwaysBounceVertical=NO;scroll.alwaysBounceHorizontal=NO;scroll.showsVerticalScrollIndicator=NO;scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;[self.view addSubview:scroll];
 UIStackView *root=[[UIStackView alloc]init];self.surface=root;root.axis=UILayoutConstraintAxisVertical;root.spacing=6;root.semanticContentAttribute=UISemanticContentAttributeForceLeftToRight;root.translatesAutoresizingMaskIntoConstraints=NO;[scroll addSubview:root];
 UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
 [NSLayoutConstraint activateConstraints:@[[scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],[scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],[scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],[root.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],[root.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-16],[root.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:6],[root.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-6],[root.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32],[root.heightAnchor constraintGreaterThanOrEqualToAnchor:scroll.frameLayoutGuide.heightAnchor constant:-12]]];
 NSLayoutConstraint *preferredHeight=[root.heightAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.heightAnchor constant:-12];preferredHeight.priority=750;preferredHeight.active=YES;
 UILabel *title=[[UILabel alloc]init];self.logo=title;UIFont *font=[UIFont systemFontOfSize:34 weight:UIFontWeightBlack];UIFontDescriptor *fd=[font.fontDescriptor fontDescriptorWithSymbolicTraits:UIFontDescriptorTraitItalic];if(fd)font=[UIFont fontWithDescriptor:fd size:34];
 NSString *heading=self.entryWord.length?[self.entryWord uppercaseString]:@"PAC-MAN";
 title.attributedText=[[NSAttributedString alloc]initWithString:heading attributes:@{NSFontAttributeName:font,NSKernAttributeName:@(-1.0),NSForegroundColorAttributeName:[UIColor colorWithRed:1 green:.84 blue:.20 alpha:1],NSStrokeColorAttributeName:[UIColor colorWithWhite:.98 alpha:1],NSStrokeWidthAttributeName:@(-2)}];title.accessibilityLabel=heading;title.textAlignment=NSTextAlignmentCenter;title.adjustsFontSizeToFitWidth=YES;title.minimumScaleFactor=.5;
 UIView *leftBalance=[UIView new];[leftBalance.widthAnchor constraintEqualToConstant:48].active=YES;
 self.soundButton=(SPControl *)[self button:@"Звук" caption:self.audio.enabled?@"SND":@"OFF" utility:YES prominent:self.audio.enabled action:^{[weakSelf toggleSound];}];[self.soundButton.widthAnchor constraintEqualToConstant:48].active=YES;
 self.soundButton.accessibilityLabel=self.audio.enabled?@"Выключить звуки":@"Включить звуки";
 UIStackView *headingRow=[[UIStackView alloc]initWithArrangedSubviews:@[leftBalance,title,self.soundButton]];headingRow.spacing=8;[headingRow.heightAnchor constraintEqualToConstant:44].active=YES;[root addArrangedSubview:headingRow];
 self.pauseButton=[self button:@"Пауза" caption:@"PAUSE" utility:YES prominent:YES action:^{[weakSelf pauseAction];}];
 NSArray *utilities=@[self.pauseButton,[self button:@"Новая игра" caption:@"RESET" utility:YES prominent:NO action:^{[weakSelf restartAction];}],[self button:@"Выйти" caption:@"EXIT" utility:YES prominent:NO action:^{[weakSelf closeGame];}]];
 UIStackView *toolbar=[[UIStackView alloc]initWithArrangedSubviews:utilities];toolbar.spacing=8;toolbar.distribution=UIStackViewDistributionFillEqually;[toolbar.heightAnchor constraintEqualToConstant:44].active=YES;[root addArrangedSubview:toolbar];
 self.stats=[[SPHud alloc]init];self.stats.game=&_game;[self.stats.heightAnchor constraintEqualToConstant:54].active=YES;[root addArrangedSubview:self.stats];
 // The board is the only flexible row, so the whole game fits without scrolling.
 self.board=[[SPBoard alloc]init];self.board.backgroundColor=UIColor.clearColor;self.board.game=&_game;self.board.userInteractionEnabled=YES;self.board.contentMode=UIViewContentModeRedraw;
 [self.board setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisVertical];[self.board setContentCompressionResistancePriority:100 forAxis:UILayoutConstraintAxisVertical];
 [self.board.heightAnchor constraintGreaterThanOrEqualToConstant:150].active=YES;[root addArrangedSubview:self.board];
 UIPanGestureRecognizer *drag=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(dragOnBoard:)];
 drag.minimumNumberOfTouches=1;drag.maximumNumberOfTouches=1;drag.cancelsTouchesInView=NO;drag.delaysTouchesBegan=NO;drag.delaysTouchesEnded=NO;
 [self.board addGestureRecognizer:drag];[scroll.panGestureRecognizer requireGestureRecognizerToFail:drag];
 self.status=[[UILabel alloc]init];self.status.font=[UIFont systemFontOfSize:14 weight:UIFontWeightMedium];self.status.textColor=[UIColor colorWithWhite:.78 alpha:1];self.status.textAlignment=NSTextAlignmentCenter;[self.status.heightAnchor constraintEqualToConstant:20].active=YES;self.status.adjustsFontSizeToFitWidth=YES;self.status.minimumScaleFactor=.85;self.status.lineBreakMode=NSLineBreakByTruncatingTail;[root addArrangedSubview:self.status];
 // One-piece D-pad: 3x3 arrow layout, with a live Pac-Man hub facing input.
 self.dpad=[[SPDPad alloc]init];self.dpad.onDirection=^(int dir){[weakSelf turn:dir];};
 self.dpadHeight=[self.dpad.heightAnchor constraintEqualToConstant:156.0];self.dpadHeight.active=YES;[root addArrangedSubview:self.dpad];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(background:) name:UIApplicationWillResignActiveNotification object:nil];
 self.link=[CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];self.link.preferredFramesPerSecond=60;[self.link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
 [self refresh];
}
- (void)viewDidLayoutSubviews {
 [super viewDidLayoutSubviews];
 // Keep the board as large as possible while giving the D-pad room for thumbs.
 CGFloat h=self.view.bounds.size.height,target=h<600.0?126.0:(h<720.0?146.0:156.0);
 if(fabs(self.dpadHeight.constant-target)>0.5)self.dpadHeight.constant=target;
}
- (NSAttributedString *)introText:(NSAttributedString *)base elapsed:(double)elapsed {
 if(!base.length)return base;
 NSMutableAttributedString *text=[base mutableCopy];__block NSUInteger letter=0;
 [base.string enumerateSubstringsInRange:NSMakeRange(0,base.length) options:NSStringEnumerationByComposedCharacterSequences usingBlock:^(NSString *substring,NSRange range,NSRange enclosing,BOOL *stop){
  SPIntroColorSample sample=SPIntroColorAt(letter++,elapsed);
  CGFloat r0=0,g0=0,b0=0,a0=1,r1=0,g1=0,b1=0,a1=1;
  [SPIntroTint(sample.from) getRed:&r0 green:&g0 blue:&b0 alpha:&a0];
  [SPIntroTint(sample.to) getRed:&r1 green:&g1 blue:&b1 alpha:&a1];
  UIColor *color=[UIColor colorWithRed:r0+(r1-r0)*sample.mix green:g0+(g1-g0)*sample.mix blue:b0+(b1-b0)*sample.mix alpha:1];
  [text addAttribute:NSForegroundColorAttributeName value:color range:range];
 }];return text;
}
- (void)startIntroColors {
 if(UIAccessibilityIsReduceMotionEnabled())return;
 self.introLogoOriginal=[self.logo.attributedText copy];self.introWordOriginal=[self.introWord.attributedText copy];
 _introColorsStarted=NSProcessInfo.processInfo.systemUptime;_introColorsActive=YES;[self updateIntroColors];
}
- (void)updateIntroColors {
 if(!_introColorsActive)return;
 if(_closing||UIAccessibilityIsReduceMotionEnabled()||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){[self stopIntroColors];return;}
 double elapsed=NSProcessInfo.processInfo.systemUptime-_introColorsStarted;
 self.logo.attributedText=[self introText:self.introLogoOriginal elapsed:elapsed];
 if(self.introWord)self.introWord.attributedText=[self introText:self.introWordOriginal elapsed:elapsed];
}
- (void)stopIntroColors {
 _introColorsActive=NO;
 if(self.introLogoOriginal)self.logo.attributedText=self.introLogoOriginal;
 if(self.introWordOriginal)self.introWord.attributedText=self.introWordOriginal;
 self.introLogoOriginal=nil;self.introWordOriginal=nil;
}
- (void)finishEntry {
 [self stopIntroColors];[self.introWord removeFromSuperview];self.introWord=nil;
 self.logo.alpha=1;_entryRunning=NO;self.surface.userInteractionEnabled=!_closing;self.entryImage=nil;self.entryFont=nil;
}
- (void)viewDidAppear:(BOOL)animated {
 [super viewDidAppear:animated];if(_appeared)return;_appeared=YES;[self.view layoutIfNeeded];
 BOOL reduce=UIAccessibilityIsReduceMotionEnabled();self.surface.alpha=0;_entryRunning=YES;self.surface.userInteractionEnabled=NO;
 BOOL fly=!reduce&&self.entryImage&&!CGRectIsNull(self.entryRect)&&!CGRectIsEmpty(self.entryRect);
 if(!fly){[self startIntroColors];[UIView animateWithDuration:reduce?.15:.30 animations:^{self.surface.alpha=1;} completion:^(BOOL done){[self finishEntry];}];return;}
 self.logo.alpha=0;
 UILabel *word=[[UILabel alloc]initWithFrame:self.entryRect];self.introWord=word;word.backgroundColor=UIColor.clearColor;word.userInteractionEnabled=NO;word.isAccessibilityElement=NO;
 word.attributedText=[[NSAttributedString alloc]initWithString:self.entryWord?:@"" attributes:@{NSFontAttributeName:self.entryFont?:[UIFont systemFontOfSize:17]}];
 word.layer.shadowColor=UIColor.whiteColor.CGColor;word.layer.shadowOpacity=.4;word.layer.shadowRadius=5;[self.view addSubview:word];
 CGRect logoText=[self.logo textRectForBounds:self.logo.bounds limitedToNumberOfLines:1];
 CGRect destination=[self.logo convertRect:logoText toView:self.view];
 CGFloat scale=MIN(destination.size.width/MAX(1,self.entryRect.size.width),destination.size.height/MAX(1,self.entryRect.size.height));
 [self startIntroColors];
 [UIView animateWithDuration:.30 animations:^{self.surface.alpha=1;}];
 [UIView animateWithDuration:.62 delay:0 usingSpringWithDamping:.91 initialSpringVelocity:.1 options:0 animations:^{word.center=CGPointMake(CGRectGetMidX(destination),CGRectGetMidY(destination));word.transform=CGAffineTransformMakeScale(scale,scale);} completion:^(BOOL done){[self finishEntry];}];
 [UIView animateWithDuration:.20 delay:.42 options:0 animations:^{word.alpha=0;self.logo.alpha=1;} completion:nil];
}
- (UIButton *)button:(NSString *)name caption:(NSString *)caption utility:(BOOL)utility prominent:(BOOL)prominent action:(void(^)(void))action {
 SPControl *b=(SPControl *)[SPControl buttonWithType:UIButtonTypeCustom];b.caption=caption;b.utility=utility;b.prominent=prominent;b.backgroundColor=UIColor.clearColor;b.accessibilityLabel=name;b.exclusiveTouch=YES;
 b.activation=action;[b addTarget:b action:@selector(activate) forControlEvents:UIControlEventTouchDown];return b;
}
- (void)toggleSound {
 self.audio.enabled=!self.audio.enabled;[NSUserDefaults.standardUserDefaults setBool:self.audio.enabled forKey:@"SelectPacman.sound.enabled.v1"];
 self.soundButton.caption=self.audio.enabled?@"SND":@"OFF";self.soundButton.prominent=self.audio.enabled;self.soundButton.accessibilityLabel=self.audio.enabled?@"Выключить звуки":@"Включить звуки";[self.soundButton setNeedsDisplay];
 if(self.audio.enabled)[self.audio play:SPFX_READY];
}
// Direction inputs apply on touch-down and never wait for a finger lift.
- (void)turn:(int)dir {
 if(_closing||_entryRunning||_paused||_game.phase==SP_PHASE_OVER)return;
 spPacTurn(&_game,dir);[self.board setNeedsDisplay];
}
- (void)dragOnBoard:(UIPanGestureRecognizer *)pan {
 UIGestureRecognizerState st=pan.state;
 if(st!=UIGestureRecognizerStateBegan&&st!=UIGestureRecognizerStateChanged&&st!=UIGestureRecognizerStateEnded)return;
 CGPoint t=[pan translationInView:self.board];CGFloat ax=fabs(t.x),ay=fabs(t.y);
 if(MAX(ax,ay)<9.0)return;
 int dir=ax>ay?(t.x>0?SP_DIR_RIGHT:SP_DIR_LEFT):(t.y>0?SP_DIR_DOWN:SP_DIR_UP);
 [pan setTranslation:CGPointZero inView:self.board];[self turn:dir];
}
- (void)pauseAction {
 if(_closing||_game.phase==SP_PHASE_OVER)return;
 _paused=!_paused;_accumulator=0.0;_lastTick=CACurrentMediaTime();self.link.paused=_paused;
 [self persist];[self refresh];
}
- (void)restartAction {
 if(_closing)return;
 BOOL wasPaused=_paused;_paused=YES;_accumulator=0.0;self.link.paused=YES;[self refresh];
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Новая игра?" message:@"Текущая партия будет сброшена." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self) w=self;
 [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x){SPGameController *s=w;if(s){s->_paused=wasPaused;s->_accumulator=0.0;s->_lastTick=CACurrentMediaTime();s.link.paused=wasPaused;[s refresh];}}]];
 [a addAction:[UIAlertAction actionWithTitle:@"Начать" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){SPGameController *s=w;if(s){[s persist];gameNew(&s->_game,arc4random());s->_paused=NO;s->_accumulator=0.0;s->_lastTick=CACurrentMediaTime();s.link.paused=NO;[s persist];[s refresh];}}]];
 [self presentViewController:a animated:YES completion:nil];
}
- (void)tick:(CADisplayLink *)link {
 [self updateIntroColors];
 (void)link;
 double now=CACurrentMediaTime();double frame=now-_lastTick;_lastTick=now;
 if(_paused||_entryRunning){_accumulator=0.0;return;}
 if(!(frame>0.0))return;if(frame>0.1)frame=0.1;
 // Fixed 120 Hz simulation steps keep speed identical on 60 and 120 Hz screens.
 _accumulator+=frame;const double step=1.0/120.0;int guard=0;unsigned events=0;BOOL wasOver=_game.phase==SP_PHASE_OVER;
 while(_accumulator>=step&&guard++<12){updateGame(&_game,step);events|=_game.events;_game.events=0;_accumulator-=step;}
 if(guard>=12)_accumulator=0.0;
 if(events){
  if(events&SP_EV_DEATH)[self.audio play:SPFX_DEATH];
  else if(events&SP_EV_GHOST)[self.audio play:SPFX_GHOST];
  else if(events&SP_EV_LEVEL)[self.audio play:SPFX_LEVEL];
  else if(events&SP_EV_EXTRA)[self.audio play:SPFX_EXTRA];
  else if(events&SP_EV_POWER)[self.audio play:SPFX_POWER];
  else if(events&SP_EV_DOT)[self.audio play:SPFX_DOT];
  else if(events&SP_EV_READY)[self.audio play:SPFX_READY];
  if(events&(SP_EV_DEATH|SP_EV_LEVEL|SP_EV_EXTRA|SP_EV_READY))[self persist];
 }
 if(!wasOver&&_game.phase==SP_PHASE_OVER){[self.audio play:SPFX_OVER];[self persist];}
 [self refresh];
}
- (void)refresh {
 [self.stats updateBest:MAX(_best,_game.score)];
 NSString *status;
 if(_game.phase==SP_PHASE_OVER)status=@"Игра окончена · RESET — заново";
 else if(_paused)status=@"Пауза · нажми PLAY";
 else if(_game.phase==SP_PHASE_READY)status=@"Приготовься!";
 else if(_game.phase==SP_PHASE_DYING)status=@"Ой!";
 else if(_game.phase==SP_PHASE_LEVEL)status=@"Уровень пройден!";
 else status=@"Крестовина, свайп по полю или стрелки";
 if(![self.status.text isEqualToString:status])self.status.text=status;
 self.board.alpha=_paused?.20:1;
 SPControl *pause=(SPControl *)self.pauseButton;NSString *caption=_paused?@"PLAY":@"PAUSE";
 if(![pause.caption isEqualToString:caption]){pause.caption=caption;pause.accessibilityLabel=_paused?@"Продолжить игру":@"Пауза";[pause setNeedsDisplay];}
 [self.board setNeedsDisplay];
}
- (void)persist {NSUserDefaults *d=NSUserDefaults.standardUserDefaults;_best=MAX(_best,_game.score);[d setInteger:_best forKey:@"SelectPacman.best.v1"];[d setObject:[NSData dataWithBytes:&_game length:sizeof _game] forKey:@"SelectPacman.state.v1"];}
- (void)background:(NSNotification *)n {
 [self finishEntry];_paused=YES;_accumulator=0.0;[self persist];[self refresh];
 self.link.paused=YES;
}
- (void)closeGame {
 if(_closing)return;_closing=YES;[self finishEntry];[self persist];[self.link invalidate];self.link=nil;[NSNotificationCenter.defaultCenter removeObserver:self];self.view.userInteractionEnabled=NO;
 UIWindow *closingWindow=gameWindow;BOOL reduce=UIAccessibilityIsReduceMotionEnabled();
 [UIView animateWithDuration:reduce?.12:.20 animations:^{self.surface.alpha=0;if(!reduce)self.surface.transform=CGAffineTransformMakeTranslation(0,24);} completion:^(BOOL finished){
  closingWindow.hidden=YES;closingWindow.rootViewController=nil;if(gameWindow==closingWindow)gameWindow=nil;[previousWindow makeKeyWindow];lastClose=NSDate.timeIntervalSinceReferenceDate;
 }];
}
- (UIStatusBarStyle)preferredStatusBarStyle {return UIStatusBarStyleLightContent;}
- (void)dealloc {[self.link invalidate];[NSNotificationCenter.defaultCenter removeObserver:self];}
@end

static BOOL UsableRect(CGRect rect) {
 return !CGRectIsNull(rect)&&!CGRectIsEmpty(rect)&&!CGRectIsInfinite(rect)&&isfinite(rect.origin.x)&&isfinite(rect.origin.y)&&isfinite(rect.size.width)&&isfinite(rect.size.height);
}
static void ShowGame(UIView *source,NSString *selected,CGRect selectedRect,CGFloat webFontSize) {
 if(!NSThread.isMainThread||gameWindow||!TriggerWord(selected)||NSDate.timeIntervalSinceReferenceDate-lastClose<2)return;
 if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
 UIWindow *origin=source.window;if(!origin)return;
 UIWindow *overlay=nil;
 if(@available(iOS 13.0,*)){
  UIWindowScene *scene=origin.windowScene;
  if(scene){if(scene.activationState!=UISceneActivationStateForegroundActive)return;overlay=[[UIWindow alloc]initWithWindowScene:scene];overlay.frame=scene.coordinateSpace.bounds;}
 }
 // Legacy iOS 12 and modern apps without scenes both use their own window.
 if(!overlay)overlay=[[UIWindow alloc]initWithFrame:origin.screen.bounds];
 // Render only the recognized word locally. Never capture the surrounding app.
 NSString *word=[selected stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
 UIFont *font=[UIFont systemFontOfSize:webFontSize>0?MIN(80,MAX(8,webFontSize)):17];UIColor *color=UIColor.blackColor;if(@available(iOS 13.0,*))color=UIColor.labelColor;
 if([source isKindOfClass:UITextView.class]){font=((UITextView *)source).font?:font;color=((UITextView *)source).textColor?:color;}
 else if([source isKindOfClass:UITextField.class]){font=((UITextField *)source).font?:font;color=((UITextField *)source).textColor?:color;}
 CGRect visible=UsableRect(selectedRect)?CGRectIntersection(selectedRect,source.bounds):CGRectNull;
 CGRect originRect=UsableRect(visible)?[source convertRect:visible toView:origin]:CGRectNull;
 UIImage *wordImage=nil;
 if(UsableRect(originRect)&&originRect.size.width<1500&&originRect.size.height<500){
  UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:originRect.size];
  wordImage=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){
   NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];style.alignment=NSTextAlignmentNatural;style.lineBreakMode=NSLineBreakByClipping;
   [word drawInRect:CGRectMake(0,0,originRect.size.width,originRect.size.height) withAttributes:@{NSFontAttributeName:font,NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:style}];
  }];
 }
 previousWindow=origin;
 gameWindow=overlay;gameWindow.windowLevel=UIWindowLevelNormal+5;if(@available(iOS 13.0,*))gameWindow.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
 SPGameController *controller=[SPGameController new];controller.entryWord=word;controller.entryFont=font;controller.entryImage=wordImage;controller.entryRect=UsableRect(originRect)?[gameWindow convertRect:originRect fromWindow:origin]:CGRectNull;
 [origin endEditing:YES];gameWindow.rootViewController=controller;[gameWindow makeKeyAndVisible];
}
static char checkKey;
static void CheckSelection(UIView<UITextInput> *view) {
 if(!NSThread.isMainThread||gameWindow)return;
 if([view isKindOfClass:UITextField.class]&&((UITextField *)view).secureTextEntry)return;
 if([view isKindOfClass:UITextView.class]&&((UITextView *)view).secureTextEntry)return;
 NSUInteger generation=[objc_getAssociatedObject(view,&checkKey) unsignedIntegerValue]+1;objc_setAssociatedObject(view,&checkKey,@(generation),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
 __weak UIView<UITextInput> *weak=view;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,450*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
  UIView<UITextInput> *v=weak;if(!v||!v.window||[objc_getAssociatedObject(v,&checkKey) unsignedIntegerValue]!=generation)return;
  UITextRange *range=v.selectedTextRange;if(!range||range.empty)return;
  NSInteger length=[v offsetFromPosition:range.start toPosition:range.end];if(length<=0||length>96)return;
  NSString *selected=[v textInRange:range];if(!TriggerWord(selected))return;
  CGRect rect=[v firstRectForRange:range];ShowGame(v,selected,rect,0);
 });
}
@interface SPWebObserver : NSObject<UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)selectionGesture:(UILongPressGestureRecognizer *)recognizer;
@end
@implementation SPWebObserver
+ (instancetype)shared {static SPWebObserver *o;static dispatch_once_t once;dispatch_once(&once,^{o=[self new];});return o;}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b{return YES;}
- (void)selectionGesture:(UILongPressGestureRecognizer *)r {
 if(r.state!=UIGestureRecognizerStateEnded||gameWindow)return;
 __weak WKWebView *weak=(WKWebView *)r.view;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,650*NSEC_PER_MSEC),dispatch_get_main_queue(),^{WKWebView *v=weak;if(!v.window||gameWindow)return;
  NSArray *aliases=[SPTriggerAliases().allObjects sortedArrayUsingSelector:@selector(compare:)];
  NSData *data=[NSJSONSerialization dataWithJSONObject:aliases options:0 error:nil];NSString *json=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];
  // Only a recognized name and its local geometry are returned, never arbitrary selected text.
  NSString *script=[NSString stringWithFormat:SPSelectionScriptTemplate,json];
  [v evaluateJavaScript:script completionHandler:^(id result,NSError *error){
   WKWebView *web=weak;if(error||!web.window||![result isKindOfClass:NSDictionary.class])return;
   NSDictionary *d=result;NSString *text=d[@"text"];if(!TriggerWord(text))return;
   CGRect rect=CGRectNull;CGFloat fontSize=17;
   NSArray *geometry=d[@"geometry"];
   if([geometry isKindOfClass:NSArray.class]&&geometry.count==8){
    BOOL numeric=YES;for(id n in geometry)if(![n isKindOfClass:NSNumber.class])numeric=NO;
    if(numeric){CGFloat viewportWidth=[geometry[6] doubleValue];CGFloat scale=viewportWidth>0?web.bounds.size.width/viewportWidth:0;
     if(isfinite(scale)&&scale>0){rect=CGRectMake(web.bounds.origin.x+([geometry[0] doubleValue]-[geometry[4] doubleValue])*scale,web.bounds.origin.y+([geometry[1] doubleValue]-[geometry[5] doubleValue])*scale,[geometry[2] doubleValue]*scale,[geometry[3] doubleValue]*scale);fontSize=[geometry[7] doubleValue]*scale;}
    }
   }
   ShowGame(web,text,rect,fontSize);
  }];
 });
}
@end
%group SelectionHooks
%hook UITextView
- (void)setSelectedTextRange:(UITextRange *)range {%orig;CheckSelection(self);}
- (void)setSelectedRange:(NSRange)range {%orig;CheckSelection(self);}
%end
%hook UITextField
- (void)setSelectedTextRange:(UITextRange *)range {%orig;CheckSelection(self);}
%end
%hook WKWebView
- (void)didMoveToWindow {%orig;static char installed;if(!self.window||objc_getAssociatedObject(self,&installed))return;
 UILongPressGestureRecognizer *r=[[UILongPressGestureRecognizer alloc]initWithTarget:[SPWebObserver shared] action:@selector(selectionGesture:)];r.minimumPressDuration=.5;r.cancelsTouchesInView=NO;r.delaysTouchesBegan=NO;r.delaysTouchesEnded=NO;r.delegate=[SPWebObserver shared];[self addGestureRecognizer:r];objc_setAssociatedObject(self,&installed,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
%end
%end
%ctor {@autoreleasepool {
 NSString *bundle=NSBundle.mainBundle.bundleIdentifier;NSString *path=NSBundle.mainBundle.bundlePath;
 if(![path hasSuffix:@".app"]||[bundle isEqualToString:@"com.apple.springboard"]||[bundle isEqualToString:@"com.apple.Preferences"])return;
 if(NSProcessInfo.processInfo.operatingSystemVersion.majorVersion<12)return;
 %init(SelectionHooks);
}}
