#import "CWBorderView.h"

#import "CWToneStyle.h"

static const CGFloat CWBorderSolidWidth = 6;
static const CGFloat CWBorderGlowWidth = 16;
static const CGFloat CWBorderSignMaxWidth = 460;
static const CGFloat CWBorderSignGap = 12;
static const CGFloat CWBorderSignPadding = 14;
static const CGFloat CWBorderSignSpacing = 8;
static const CGFloat CWBorderSignIconSize = 20;
static const CGFloat CWBorderSignCornerRadius = 10;
static const CGFloat CWBorderSignBarWidth = 4;

#pragma mark - 警示牌

/// 顶部居中的紧凑警示牌：深色圆角底、左侧强调条、图标与渲染后的文案。
@interface CWBorderSignView : NSView
@property (nonatomic, strong, readonly) NSTextField *messageLabel;
- (instancetype)initWithMessage:(NSString *)message tone:(CWTone)tone;
@end

@interface CWBorderSignView ()
@property (nonatomic) CWTone tone;
@end

@implementation CWBorderSignView

- (instancetype)initWithMessage:(NSString *)message tone:(CWTone)tone {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        _tone = tone;
        [self buildSubviewsWithMessage:message];
    }
    return self;
}

- (void)buildSubviewsWithMessage:(NSString *)message {
    NSColor *accent = [CWToneStyle accentColorForTone:self.tone];

    NSImageView *iconView = [[NSImageView alloc] initWithFrame:NSZeroRect];
    iconView.image = [NSImage imageWithSystemSymbolName:@"exclamationmark.triangle.fill"
                               accessibilityDescription:@"警告"];
    iconView.contentTintColor = accent;
    iconView.imageScaling = NSImageScaleProportionallyDown;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *messageLabel = [NSTextField wrappingLabelWithString:message];
    messageLabel.font = [NSFont systemFontOfSize:13];
    messageLabel.textColor = NSColor.whiteColor;
    messageLabel.maximumNumberOfLines = 3;
    messageLabel.lineBreakMode = NSLineBreakByWordWrapping;
    [messageLabel setContentHuggingPriority:NSLayoutPriorityDefaultLow
                            forOrientation:NSLayoutConstraintOrientationHorizontal];
    [messageLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                          forOrientation:NSLayoutConstraintOrientationHorizontal];
    _messageLabel = messageLabel;

    NSStackView *stack = [NSStackView stackViewWithViews:@[iconView, messageLabel]];
    stack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    stack.alignment = NSLayoutAttributeTop;
    stack.spacing = CWBorderSignSpacing;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:stack];

    CGFloat leadingInset = CWBorderSignPadding + CWBorderSignBarWidth;
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:leadingInset],
        [stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-CWBorderSignPadding],
        [stack.topAnchor constraintEqualToAnchor:self.topAnchor constant:CWBorderSignPadding],
        [stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-CWBorderSignPadding],
        [iconView.widthAnchor constraintEqualToConstant:CWBorderSignIconSize],
        [iconView.heightAnchor constraintEqualToConstant:CWBorderSignIconSize],
    ]];
}

- (BOOL)isFlipped {
    return YES;
}

- (void)drawRect:(NSRect)dirtyRect {
    NSRect rect = NSInsetRect(self.bounds, 1, 1);
    if (NSIsEmptyRect(rect)) {
        return;
    }
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect
                                                        xRadius:CWBorderSignCornerRadius
                                                        yRadius:CWBorderSignCornerRadius];

    NSColor *accent = [CWToneStyle accentColorForTone:self.tone];
    [[CWToneStyle translucentBackgroundColorForTone:self.tone] setFill];
    [path fill];

    [NSGraphicsContext saveGraphicsState];
    [path addClip];
    [accent setFill];
    NSRectFill(NSMakeRect(0, 0, CWBorderSignBarWidth, NSHeight(self.bounds)));
    [NSGraphicsContext restoreGraphicsState];

    [accent setStroke];
    path.lineWidth = 1;
    [path stroke];
}

@end

#pragma mark - 描边视图

@interface CWBorderView ()
@property (nonatomic, strong) CWBorderSignView *signView;
@property (nonatomic, strong) NSLayoutConstraint *signTopConstraint;
@property (nonatomic, strong) NSLayoutConstraint *signCenterXConstraint;
@property (nonatomic, strong) NSLayoutConstraint *signWidthConstraint;
@property (nonatomic, assign) CGFloat signTextWidth;
@property (nonatomic) CWTone tone;
@end

@implementation CWBorderView

- (instancetype)initWithMessage:(NSString *)message tone:(CWTone)tone {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        _tone = tone;
        [self buildSignWithMessage:message];
    }
    return self;
}

- (BOOL)isFlipped {
    return YES;
}

- (BOOL)isOpaque {
    return NO;
}

- (void)setPeeking:(BOOL)peeking {
    if (_peeking == peeking) {
        return;
    }
    _peeking = peeking;
    [self setNeedsDisplay:YES];
}

- (NSRect)hoverRegionInWindow {
    if (self.signView == nil) {
        return NSZeroRect;
    }
    return [self.signView convertRect:self.signView.bounds toView:nil];
}

- (void)buildSignWithMessage:(NSString *)message {
    CWBorderSignView *sign = [[CWBorderSignView alloc] initWithMessage:message tone:self.tone];
    [self addSubview:sign];
    self.signView = sign;

    // 视图是 flipped 的，topAnchor 的常量向下为正：警示牌从 visibleFrame 顶边内缩。
    self.signTopConstraint = [sign.topAnchor constraintEqualToAnchor:self.topAnchor constant:0];
    self.signCenterXConstraint = [sign.centerXAnchor constraintEqualToAnchor:self.centerXAnchor constant:0];
    self.signWidthConstraint = [sign.widthAnchor constraintEqualToConstant:CWBorderSignMaxWidth];
    [NSLayoutConstraint activateConstraints:@[
        self.signTopConstraint,
        self.signCenterXConstraint,
        self.signWidthConstraint,
        [sign.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor
                                                        constant:CWBorderGlowWidth + CWBorderSignGap],
        [sign.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor
                                                     constant:-(CWBorderGlowWidth + CWBorderSignGap)],
    ]];
}

/// 把 `window.screen.visibleFrame` 换算到本视图（flipped）坐标系。
- (NSRect)visibleFrameInView {
    NSWindow *window = self.window;
    NSScreen *screen = window.screen;
    if (window == nil || screen == nil) {
        return self.bounds;
    }
    NSRect visibleFrame = screen.visibleFrame;
    NSRect inWindow = [window convertRectFromScreen:visibleFrame];
    return [self convertRect:inWindow fromView:nil];
}

- (void)updateSignLayout {
    NSRect visibleFrame = [self visibleFrameInView];
    if (NSWidth(visibleFrame) <= 0 || NSHeight(visibleFrame) <= 0) {
        return;
    }

    CGFloat margin = CWBorderGlowWidth + CWBorderSignGap;
    CGFloat availableWidth = NSWidth(visibleFrame) - 2 * margin;
    if (availableWidth <= 0) {
        return;
    }
    CGFloat signWidth = MIN(CWBorderSignMaxWidth, availableWidth);
    if (fabs(self.signTextWidth - signWidth) > 0.5) {
        self.signTextWidth = signWidth;
        self.signWidthConstraint.constant = signWidth;
        self.signView.messageLabel.preferredMaxLayoutWidth =
            MAX(signWidth - 2 * CWBorderSignPadding - CWBorderSignBarWidth
                - CWBorderSignIconSize - CWBorderSignSpacing, 0);
    }

    CGFloat topOffset = NSMinY(visibleFrame) + margin;
    if (fabs(self.signTopConstraint.constant - topOffset) > 0.5) {
        self.signTopConstraint.constant = topOffset;
    }

    CGFloat centerOffset = NSMidX(visibleFrame) - NSMidX(self.bounds);
    if (fabs(self.signCenterXConstraint.constant - centerOffset) > 0.5) {
        self.signCenterXConstraint.constant = centerOffset;
    }
}

- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    [self updateSignLayout];
    self.needsDisplay = YES;
}

- (void)layout {
    [super layout];
    [self updateSignLayout];
}

- (void)drawRect:(NSRect)dirtyRect {
    NSRect visibleFrame = [self visibleFrameInView];
    if (NSIsEmptyRect(visibleFrame)) {
        return;
    }

    // 半像素内缩，保证最外层描边完全落在 visibleFrame 内，不压到菜单栏或 Dock。
    NSRect edgeRect = NSInsetRect(visibleFrame, 0.5, 0.5);
    NSColor *accent = [CWToneStyle accentColorForTone:self.tone];
    CGFloat visibility = self.peeking ? 0.15 : 1.0;
    for (CGFloat inset = 0; inset < CWBorderGlowWidth; inset += 1.0) {
        CGFloat alpha;
        if (inset < CWBorderSolidWidth) {
            alpha = 1.0;
        } else {
            CGFloat progress = (inset - CWBorderSolidWidth) / (CWBorderGlowWidth - CWBorderSolidWidth);
            alpha = pow(1.0 - progress, 1.6) * 0.7;
        }
        [[accent colorWithAlphaComponent:alpha * visibility] setStroke];
        NSBezierPath *path = [NSBezierPath bezierPathWithRect:NSInsetRect(edgeRect, inset, inset)];
        path.lineWidth = 1;
        [path stroke];
    }
}

@end
