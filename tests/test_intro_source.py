from pathlib import Path
root=Path(__file__).resolve().parents[1];source=(root/'Tweak.xm').read_text(encoding='utf-8')
# Per-letter intro palette, shared frame source and lifecycle cleanup.
assert 'NSStringEnumerationByComposedCharacterSequences' in source
assert 'SPIntroColorAt(letter++,elapsed)' in source
assert 'SPIntroTint(sample.from)' in source and 'SPIntroTint(sample.to)' in source
assert 'if(UIAccessibilityIsReduceMotionEnabled())return;' in source
assert 'CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)' in source
assert 'self.link.preferredFramesPerSecond=60' in source
assert 'timerWithTimeInterval:' not in source
assert '- (void)tick:(CADisplayLink *)link {\n [self updateIntroColors];' in source
assert '- (void)background:(NSNotification *)n {\n [self finishEntry];' in source
assert '_closing=YES;[self finishEntry];' in source
assert 'self.introLogoOriginal=nil;self.introWordOriginal=nil;' in source
assert source.count('displayLinkWithTarget:')==1
assert 'animationRepeatCount' not in source
# Controls react on touch-down, with forgiving hit areas and one-piece D-pad.
assert 'forControlEvents:UIControlEventTouchDown' in source
assert 'UIControlEventTouchUpInside' not in source
assert 'UIControlEventTouchDownRepeat' not in source
assert 'pointInside:(CGPoint)point withEvent:(UIEvent *)event' in source
assert 'CGRectInset(self.bounds,-4,-6)' in source
assert '@interface SPDPad : UIView' in source
assert 'touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event' in source
assert 'touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event' in source
assert 'touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event' in source
assert 'touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event' in source
assert 'UIAccessibilityCustomAction' in source
assert 'UIPanGestureRecognizer alloc' in source
assert 'UISwipeGestureRecognizer' not in source
assert 'requireGestureRecognizerToFail:drag' in source
# Frame pacing: 60 Hz display link feeding fixed 120 Hz simulation steps.
assert 'while(_accumulator>=step&&guard++<12)' in source
assert 'const double step=1.0/120.0' in source
assert 'CACurrentMediaTime()' in source
assert 'frame>0.1' in source
assert 'UIGestureRecognizerStateBegan' in source and 'UIGestureRecognizerStateEnded' in source
assert 'self.link.paused=_paused;' in source
assert 'self.link.paused=YES' in source
assert '.link.paused=NO' in source
assert '[self.link invalidate]' in source
assert 'self.link=nil' in source
# The static maze is cached as an image instead of being redrawn each frame.
assert 'mazeImageForSize:' in source
assert '_mazeImage' in source
assert 'CGSizeEqualToSize(_mazeImageSize,size)' in source
assert '[self.stats updateBest:MAX(_best,_game.score)]' in source
assert 'updateBest:(int)best' in source
assert "if(![self.status.text isEqualToString:status])self.status.text=status;" in source
print('PASS: intro colors, display-link pacing, cached maze, 120 Hz steps, touch-down controls, D-pad and cleanup.')
