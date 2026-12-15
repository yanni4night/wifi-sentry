#import "CWBannerView.h"

#import "CWToneStyle.h"

static const CGFloat CWBannerHorizontalMargin = 16;
static const CGFloat CWBannerVerticalMargin = 10;
static const CGFloat CWBannerMinimumHeight = 48;
static const CGFloat CWBannerBottomBorderHeight = 2;
static const CGFloat CWBannerIconSize = 18;
static const CGFloat CWBannerSpacing = 10;

@interface CWBannerView ()
@property (nonatomic, strong) NSTextField *messageLabel;
@property (nonatomic) CWTone tone;
@end

@implementation CWBannerView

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
    messageLabel.maximumNumberOfLines = 2;
    messageLabel.lineBreakMode = NSLineBreakByWordWrapping;
    [messageLabel setContentHuggingPriority:NSLayoutPriorityDefaultLow
                            forOrientation:NSLayoutConstraintOrientationHorizontal];
    [messageLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                          forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.messageLabel = messageLabel;

    NSStackView *stack = [NSStackView stackViewWithViews:@[iconView, messageLabel]];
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
    [[CWToneStyle translucentBackgroundColorForTone:self.tone] setFill];
    NSRectFill(self.bounds);

    [[CWToneStyle accentColorForTone:self.tone] setFill];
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
    CGFloat fixedWidth = 2 * CWBannerHorizontalMargin + CWBannerIconSize + CWBannerSpacing;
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
