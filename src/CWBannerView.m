#import "CWBannerView.h"

static const CGFloat CWBannerHorizontalMargin = 16;
static const CGFloat CWBannerVerticalMargin = 10;
static const CGFloat CWBannerMinimumHeight = 48;
static const CGFloat CWBannerBottomBorderHeight = 2;
static const CGFloat CWBannerIconSize = 18;
static const CGFloat CWBannerSpacing = 10;

static NSColor *CWBannerBackgroundColor(void) {
    return [NSColor colorWithSRGBRed:0x4A / 255.0 green:0x0E / 255.0 blue:0x0E / 255.0 alpha:1.0];
}

static NSColor *CWBannerAccentColor(void) {
    return [NSColor colorWithSRGBRed:0.93 green:0.20 blue:0.20 alpha:1.0];
}

@interface CWBannerView ()
@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *ssidLabel;
@property (nonatomic, strong) NSTextField *messageLabel;
@end

@implementation CWBannerView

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
    iconView.contentTintColor = CWBannerAccentColor();
    iconView.imageScaling = NSImageScaleProportionallyDown;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *titleLabel = [NSTextField labelWithString:@"网络安全警告"];
    titleLabel.font = [NSFont boldSystemFontOfSize:14];
    titleLabel.textColor = NSColor.whiteColor;
    titleLabel.lineBreakMode = NSLineBreakByClipping;
    [titleLabel setContentHuggingPriority:NSLayoutPriorityRequired
                          forOrientation:NSLayoutConstraintOrientationHorizontal];
    [titleLabel setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                        forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.titleLabel = titleLabel;

    NSTextField *ssidLabel = [NSTextField labelWithString:[NSString stringWithFormat:@"当前网络：%@", ssid]];
    ssidLabel.font = [NSFont systemFontOfSize:12];
    ssidLabel.textColor = [NSColor.whiteColor colorWithAlphaComponent:0.85];
    ssidLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [ssidLabel setContentHuggingPriority:NSLayoutPriorityDefaultHigh
                         forOrientation:NSLayoutConstraintOrientationHorizontal];
    // SSID 优先完整显示：只有正文可以比它先被压缩。
    [ssidLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultHigh + 1
                                       forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.ssidLabel = ssidLabel;

    NSTextField *messageLabel = [NSTextField wrappingLabelWithString:message];
    messageLabel.font = [NSFont systemFontOfSize:12];
    messageLabel.textColor = NSColor.whiteColor;
    messageLabel.maximumNumberOfLines = 2;
    messageLabel.lineBreakMode = NSLineBreakByWordWrapping;
    [messageLabel setContentHuggingPriority:NSLayoutPriorityDefaultLow
                            forOrientation:NSLayoutConstraintOrientationHorizontal];
    [messageLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                          forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.messageLabel = messageLabel;

    NSStackView *stack = [NSStackView stackViewWithViews:@[iconView, titleLabel, ssidLabel, messageLabel]];
    stack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    stack.alignment = NSLayoutAttributeCenterY;
    stack.spacing = CWBannerSpacing;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:CWBannerHorizontalMargin],
        [stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-CWBannerHorizontalMargin],
        [stack.topAnchor constraintEqualToAnchor:self.topAnchor constant:CWBannerVerticalMargin],
        [stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor
                                          constant:-(CWBannerVerticalMargin + CWBannerBottomBorderHeight)],
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:CWBannerMinimumHeight],
        [iconView.widthAnchor constraintEqualToConstant:CWBannerIconSize],
        [iconView.heightAnchor constraintEqualToConstant:CWBannerIconSize],
    ]];
}

- (BOOL)isFlipped {
    return YES;
}

- (void)drawRect:(NSRect)dirtyRect {
    [CWBannerBackgroundColor() setFill];
    NSRectFill(self.bounds);

    [CWBannerAccentColor() setFill];
    NSRectFill(NSMakeRect(0, NSHeight(self.bounds) - CWBannerBottomBorderHeight,
                          NSWidth(self.bounds), CWBannerBottomBorderHeight));
}

- (CGFloat)fittingHeightForWidth:(CGFloat)width {
    if (width <= 0) {
        return CWBannerMinimumHeight;
    }

    NSLayoutConstraint *widthConstraint = [self.widthAnchor constraintEqualToConstant:width];
    widthConstraint.active = YES;

    // 先按固定元素宽度估算正文可用宽度，让换行标签参与高度计算。
    CGFloat fixedWidth = 2 * CWBannerHorizontalMargin + CWBannerIconSize
        + self.titleLabel.intrinsicContentSize.width
        + self.ssidLabel.intrinsicContentSize.width
        + 3 * CWBannerSpacing;
    self.messageLabel.preferredMaxLayoutWidth = MAX(width - fixedWidth, 0);

    [self layoutSubtreeIfNeeded];
    // 用布局后的真实宽度修正一次，避免估算偏差影响换行。
    CGFloat laidOutMessageWidth = NSWidth(self.messageLabel.frame);
    if (laidOutMessageWidth > 0 && fabs(laidOutMessageWidth - self.messageLabel.preferredMaxLayoutWidth) > 0.5) {
        self.messageLabel.preferredMaxLayoutWidth = laidOutMessageWidth;
        [self layoutSubtreeIfNeeded];
    }

    CGFloat height = ceil(self.fittingSize.height);
    widthConstraint.active = NO;
    return MAX(height, CWBannerMinimumHeight);
}

@end
