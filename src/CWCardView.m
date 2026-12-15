#import "CWCardView.h"

static const CGFloat CWCardGlowMargin = 12;
static const CGFloat CWCardCornerRadius = 14;
static const CGFloat CWCardContentInset = 20;
static const CGFloat CWCardBorderWidth = 3;
static const CGFloat CWCardIconSize = 22;
static const CGFloat CWCardSpacing = 8;
static const CGFloat CWCardMinimumHeight = 96;

static NSColor *CWCardBackgroundColor(void) {
    return [NSColor colorWithSRGBRed:0.12 green:0.12 blue:0.13 alpha:1.0];
}

static NSColor *CWCardAccentColor(void) {
    return [NSColor colorWithSRGBRed:0.93 green:0.20 blue:0.20 alpha:1.0];
}

@interface CWCardView ()
@property (nonatomic, strong) NSTextField *ssidLabel;
@property (nonatomic, strong) NSTextField *messageLabel;
@end

@implementation CWCardView

+ (CGFloat)glowMargin {
    return CWCardGlowMargin;
}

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
    iconView.contentTintColor = CWCardAccentColor();
    iconView.imageScaling = NSImageScaleProportionallyDown;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *titleLabel = [NSTextField labelWithString:@"网络安全警告"];
    titleLabel.font = [NSFont boldSystemFontOfSize:16];
    titleLabel.textColor = NSColor.whiteColor;
    titleLabel.lineBreakMode = NSLineBreakByClipping;
    [titleLabel setContentHuggingPriority:NSLayoutPriorityRequired
                          forOrientation:NSLayoutConstraintOrientationHorizontal];
    [titleLabel setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                        forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSStackView *titleRow = [NSStackView stackViewWithViews:@[iconView, titleLabel]];
    titleRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    titleRow.alignment = NSLayoutAttributeCenterY;
    titleRow.spacing = CWCardSpacing;
    titleRow.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *ssidLabel = [NSTextField labelWithString:[NSString stringWithFormat:@"当前网络：%@", ssid]];
    ssidLabel.font = [NSFont systemFontOfSize:13];
    ssidLabel.textColor = [NSColor.whiteColor colorWithAlphaComponent:0.85];
    ssidLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [ssidLabel setContentHuggingPriority:NSLayoutPriorityDefaultHigh
                         forOrientation:NSLayoutConstraintOrientationHorizontal];
    // SSID 优先完整显示：只有正文可以比它先被压缩。
    [ssidLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultHigh + 1
                                        forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.ssidLabel = ssidLabel;

    NSTextField *messageLabel = [NSTextField wrappingLabelWithString:message];
    messageLabel.font = [NSFont systemFontOfSize:13];
    messageLabel.textColor = NSColor.whiteColor;
    messageLabel.maximumNumberOfLines = 0;
    messageLabel.lineBreakMode = NSLineBreakByWordWrapping;
    [messageLabel setContentHuggingPriority:NSLayoutPriorityDefaultLow
                             forOrientation:NSLayoutConstraintOrientationHorizontal];
    [messageLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                           forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.messageLabel = messageLabel;

    NSStackView *stack = [NSStackView stackViewWithViews:@[titleRow, ssidLabel, messageLabel]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeWidth;
    stack.spacing = CWCardSpacing;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:stack];

    CGFloat inset = CWCardGlowMargin + CWCardContentInset;
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:inset],
        [stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-inset],
        [stack.topAnchor constraintEqualToAnchor:self.topAnchor constant:inset],
        [stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-inset],
        [iconView.widthAnchor constraintEqualToConstant:CWCardIconSize],
        [iconView.heightAnchor constraintEqualToConstant:CWCardIconSize],
    ]];
}

- (BOOL)isFlipped {
    return YES;
}

- (void)drawRect:(NSRect)dirtyRect {
    NSRect cardRect = NSInsetRect(self.bounds, CWCardGlowMargin, CWCardGlowMargin);
    if (NSIsEmptyRect(cardRect)) {
        return;
    }
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:cardRect
                                                        xRadius:CWCardCornerRadius
                                                        yRadius:CWCardCornerRadius];

    // 先在卡片形状周围画柔和红色外发光，再画不透明底和 3pt 红色描边。
    NSShadow *glow = [[NSShadow alloc] init];
    glow.shadowColor = [CWCardAccentColor() colorWithAlphaComponent:0.9];
    glow.shadowBlurRadius = 10;
    glow.shadowOffset = NSMakeSize(0, 0);

    [NSGraphicsContext saveGraphicsState];
    [glow set];
    [CWCardBackgroundColor() setFill];
    [path fill];
    [NSGraphicsContext restoreGraphicsState];

    [CWCardAccentColor() setStroke];
    path.lineWidth = CWCardBorderWidth;
    [path stroke];
}

- (CGFloat)fittingHeightForWidth:(CGFloat)width {
    if (width <= 0) {
        return CWCardMinimumHeight;
    }

    NSLayoutConstraint *widthConstraint =
        [self.widthAnchor constraintEqualToConstant:width + 2 * CWCardGlowMargin];
    widthConstraint.active = YES;

    self.messageLabel.preferredMaxLayoutWidth =
        MAX(width - 2 * (CWCardGlowMargin + CWCardContentInset), 0);

    [self layoutSubtreeIfNeeded];
    // 用布局后的真实宽度修正一次，避免估算偏差影响换行。
    CGFloat laidOutMessageWidth = NSWidth(self.messageLabel.frame);
    if (laidOutMessageWidth > 0
        && fabs(laidOutMessageWidth - self.messageLabel.preferredMaxLayoutWidth) > 0.5) {
        self.messageLabel.preferredMaxLayoutWidth = laidOutMessageWidth;
        [self layoutSubtreeIfNeeded];
    }

    CGFloat height = ceil(self.fittingSize.height) - 2 * CWCardGlowMargin;
    widthConstraint.active = NO;
    return MAX(height, CWCardMinimumHeight);
}

@end
