#import "CWBorderView.h"

static const CGFloat CWBorderSolidWidth = 12;
static const CGFloat CWBorderGlowWidth = 28;
static const CGFloat CWBorderSignMaxWidth = 460;
static const CGFloat CWBorderSignGap = 12;
static const CGFloat CWBorderSignPadding = 14;
static const CGFloat CWBorderSignSpacing = 8;
static const CGFloat CWBorderSignIconSize = 20;
static const CGFloat CWBorderSignCornerRadius = 10;
static const CGFloat CWBorderSignBarWidth = 4;

static NSColor *CWBorderAccentColor(void) {
    return [NSColor colorWithSRGBRed:0.93 green:0.20 blue:0.20 alpha:1.0];
}

static NSColor *CWBorderSignBackgroundColor(void) {
    return [NSColor colorWithSRGBRed:0.12 green:0.12 blue:0.13 alpha:1.0];
}

#pragma mark - 警示牌

/// 顶部居中的紧凑警示牌：深色圆角底、红色左边条、图标、标题、SSID 与正文。
@interface CWBorderSignView : NSView
@property (nonatomic, strong, readonly) NSTextField *messageLabel;
- (instancetype)initWithSSID:(NSString *)ssid message:(NSString *)message;
@end

@implementation CWBorderSignView

- (instancetype)initWithSSID:(NSString *)ssid message:(NSString *)message {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        [self buildSubviewsWithSSID:ssid message:message];
    }
    return self;
}

- (void)buildSubviewsWithSSID:(NSString *)ssid message:(NSString *)message {
    NSImageView *iconView = [[NSImageView alloc] initWithFrame:NSZeroRect];
    iconView.image = [NSImage imageWithSystemSymbolName:@"exclamationmark.triangle.fill"
                               accessibilityDescription:@"网络安全警告"];
    iconView.contentTintColor = CWBorderAccentColor();
    iconView.imageScaling = NSImageScaleProportionallyDown;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *titleLabel = [NSTextField labelWithString:@"网络安全警告"];
    titleLabel.font = [NSFont boldSystemFontOfSize:15];
    titleLabel.textColor = NSColor.whiteColor;
    titleLabel.lineBreakMode = NSLineBreakByClipping;
    [titleLabel setContentHuggingPriority:NSLayoutPriorityRequired
                          forOrientation:NSLayoutConstraintOrientationHorizontal];
    [titleLabel setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                        forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSStackView *titleRow = [NSStackView stackViewWithViews:@[iconView, titleLabel]];
    titleRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    titleRow.alignment = NSLayoutAttributeCenterY;
    titleRow.spacing = CWBorderSignSpacing;
    titleRow.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *ssidLabel = [NSTextField labelWithString:[NSString stringWithFormat:@"当前网络：%@", ssid]];
    ssidLabel.font = [NSFont systemFontOfSize:12];
    ssidLabel.textColor = [NSColor.whiteColor colorWithAlphaComponent:0.85];
    ssidLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [ssidLabel setContentHuggingPriority:NSLayoutPriorityDefaultHigh
                         forOrientation:NSLayoutConstraintOrientationHorizontal];
    // SSID 优先完整显示：只有正文可以比它先被压缩。
    [ssidLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultHigh + 1
                                       forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSTextField *messageLabel = [NSTextField wrappingLabelWithString:message];
    messageLabel.font = [NSFont systemFontOfSize:12];
    messageLabel.textColor = NSColor.whiteColor;
    messageLabel.maximumNumberOfLines = 3;
    messageLabel.lineBreakMode = NSLineBreakByWordWrapping;
    [messageLabel setContentHuggingPriority:NSLayoutPriorityDefaultLow
                            forOrientation:NSLayoutConstraintOrientationHorizontal];
    [messageLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                          forOrientation:NSLayoutConstraintOrientationHorizontal];
    _messageLabel = messageLabel;

    NSStackView *stack = [NSStackView stackViewWithViews:@[titleRow, ssidLabel, messageLabel]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeWidth;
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

    [CWBorderSignBackgroundColor() setFill];
    [path fill];

    [NSGraphicsContext saveGraphicsState];
    [path addClip];
    [CWBorderAccentColor() setFill];
    NSRectFill(NSMakeRect(0, 0, CWBorderSignBarWidth, NSHeight(self.bounds)));
    [NSGraphicsContext restoreGraphicsState];

    [CWBorderAccentColor() setStroke];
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
@end

@implementation CWBorderView

- (instancetype)initWithSSID:(NSString *)ssid message:(NSString *)message {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        [self buildSignWithSSID:ssid message:message];
    }
    return self;
}

- (BOOL)isFlipped {
    return YES;
}

- (BOOL)isOpaque {
    return NO;
}

- (void)buildSignWithSSID:(NSString *)ssid message:(NSString *)message {
    CWBorderSignView *sign = [[CWBorderSignView alloc] initWithSSID:ssid message:message];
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
            MAX(signWidth - 2 * CWBorderSignPadding - CWBorderSignBarWidth, 0);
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
    NSColor *accent = CWBorderAccentColor();
    for (CGFloat inset = 0; inset < CWBorderGlowWidth; inset += 1.0) {
        CGFloat alpha;
        if (inset < CWBorderSolidWidth) {
            alpha = 1.0;
        } else {
            CGFloat progress = (inset - CWBorderSolidWidth) / (CWBorderGlowWidth - CWBorderSolidWidth);
            alpha = pow(1.0 - progress, 1.6) * 0.7;
        }
        [[accent colorWithAlphaComponent:alpha] setStroke];
        NSBezierPath *path = [NSBezierPath bezierPathWithRect:NSInsetRect(edgeRect, inset, inset)];
        path.lineWidth = 1;
        [path stroke];
    }
}

@end
