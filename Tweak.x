// InstaGlassBar: a transparent floating glass bar behind Instagram's bottom tab bar.
//  iOS 26+  : the system's real Liquid Glass (UIGlassEffect), capsule-shaped, left unclipped so the
//             lensing and the light at the edges are drawn by the system itself.
//  iOS 15-25: no system Liquid Glass exists, so this is a blur with a sheen, a lit rim and a soft shadow.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static char kPaneKey;

@interface IGGlassPane : UIView
@property (nonatomic, strong) UIVisualEffectView *effectView;
@property (nonatomic, strong) CAGradientLayer *sheen, *rim;
@property (nonatomic, strong) CAShapeLayer *rimMask;
@property (nonatomic) BOOL realGlass;
@end

@implementation IGGlassPane

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO;
    self.backgroundColor = UIColor.clearColor;

    UIVisualEffect *effect = nil;
    Class glass = NSClassFromString(@"UIGlassEffect");
    SEL make = NSSelectorFromString(@"effectWithStyle:");
    if (glass && [glass respondsToSelector:make]) {
        id e = ((id (*)(Class, SEL, NSInteger))objc_msgSend)(glass, make, 0);   // 0 = regular
        if ([e isKindOfClass:UIVisualEffect.class]) { effect = e; _realGlass = YES; }
    }
    if (!effect) effect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial];
    _effectView = [[UIVisualEffectView alloc] initWithEffect:effect];
    [self addSubview:_effectView];

    if (!_realGlass) {
        self.layer.shadowColor = UIColor.blackColor.CGColor;
        self.layer.shadowOpacity = 0.20;
        self.layer.shadowRadius = 16;
        self.layer.shadowOffset = CGSizeMake(0, 6);

        _sheen = [CAGradientLayer layer];
        _sheen.colors = @[(id)[UIColor colorWithWhite:1 alpha:0.30].CGColor,
                          (id)[UIColor colorWithWhite:1 alpha:0.04].CGColor,
                          (id)[UIColor colorWithWhite:1 alpha:0.14].CGColor];
        _sheen.locations = @[@0, @0.55, @1];
        [_effectView.contentView.layer addSublayer:_sheen];

        _rim = [CAGradientLayer layer];
        _rim.colors = @[(id)[UIColor colorWithWhite:1 alpha:0.85].CGColor,
                        (id)[UIColor colorWithWhite:1 alpha:0.10].CGColor,
                        (id)[UIColor colorWithWhite:1 alpha:0.45].CGColor];
        _rim.startPoint = CGPointMake(0.1, 0);
        _rim.endPoint = CGPointMake(0.9, 1);
        _rimMask = [CAShapeLayer layer];
        _rimMask.fillColor = nil;
        _rimMask.strokeColor = UIColor.whiteColor.CGColor;
        _rimMask.lineWidth = 1.0;
        _rim.mask = _rimMask;
        [self.layer addSublayer:_rim];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    CGFloat radius = b.size.height / 2;
    _effectView.frame = b;

    BOOL shaped = NO;
    if (_realGlass) {
        // The system draws the glass to this shape; clipping would flatten it.
        Class config = NSClassFromString(@"UICornerConfiguration");
        SEL capsule = NSSelectorFromString(@"capsuleConfiguration");
        SEL set = NSSelectorFromString(@"setCornerConfiguration:");
        if (config && [config respondsToSelector:capsule] && [_effectView respondsToSelector:set]) {
            id shape = ((id (*)(Class, SEL))objc_msgSend)(config, capsule);
            ((void (*)(id, SEL, id))objc_msgSend)(_effectView, set, shape);
            _effectView.clipsToBounds = NO;
            shaped = YES;
        }
    }
    if (!shaped) {
        _effectView.layer.cornerRadius = radius;
        _effectView.layer.cornerCurve = kCACornerCurveContinuous;
        _effectView.clipsToBounds = YES;
    }
    if (!_realGlass) {
        self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:b cornerRadius:radius].CGPath;
        _sheen.frame = _effectView.bounds;
        _rim.frame = b;
        _rimMask.frame = b;
        _rimMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(b, 0.5, 0.5) cornerRadius:radius].CGPath;
    }
}
@end

// The bar's own opaque backgrounds and hairline go clear so the glass is what shows.
static void clearBackgrounds(UIView *bar, UIView *pane) {
    bar.backgroundColor = UIColor.clearColor;
    bar.layer.shadowOpacity = 0;
    for (UIView *sub in bar.subviews) {
        if (sub == pane) continue;
        BOOL coversBar = sub.bounds.size.width >= bar.bounds.size.width - 1;
        BOOL isBackground = coversBar && ![sub isKindOfClass:UIControl.class] && sub.subviews.count == 0;
        if (isBackground || [sub isKindOfClass:UIVisualEffectView.class]) {
            sub.backgroundColor = UIColor.clearColor;
            sub.alpha = 0;
        }
    }
}

static void ApplyGlass(UIView *bar) {
    if (!bar.window || CGRectIsEmpty(bar.bounds)) return;
    IGGlassPane *pane = objc_getAssociatedObject(bar, &kPaneKey);
    if (!pane) {
        pane = [[IGGlassPane alloc] initWithFrame:CGRectZero];
        objc_setAssociatedObject(bar, &kPaneKey, pane, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (pane.superview != bar) [bar insertSubview:pane atIndex:0];
    CGFloat bottom = bar.safeAreaInsets.bottom;
    CGFloat content = MAX(bar.bounds.size.height - bottom, 44);
    pane.frame = CGRectMake(16, 4, bar.bounds.size.width - 32, content - 8);
    clearBackgrounds(bar, pane);
}

%hook IGTabBar
- (void)layoutSubviews { %orig; ApplyGlass(self); }
- (void)didMoveToWindow { %orig; [self setNeedsLayout]; }
%end

%hook UITabBar
- (void)layoutSubviews { %orig; ApplyGlass(self); }
%end
