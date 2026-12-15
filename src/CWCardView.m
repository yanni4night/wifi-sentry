#import "CWCardView.h"

#import "CWToneStyle.h"

static const CGFloat CWCardGlowMargin = 12;
static const CGFloat CWCardCornerRadius = 14;
static const CGFloat CWCardContentInset = 20;
static const CGFloat CWCardBorderWidth = 3;
static const CGFloat CWCardIconSize = 22;
static const CGFloat CWCardSpacing = 8;
static const CGFloat CWCardMinimumHeight = 96;

@interface CWCardView ()
@property (nonatomic, strong) NSTextField *messageLabel;
@property (nonatomic) CWTone tone;
@end

@implementation CWCardView

+ (CGFloat)glowMargin {
    return CWCardGlowMargin;
}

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
    messageLabel.maximumNumberOfLines = 0;
    messageLabel.lineBreakMode = NSLineBreakByWordWrapping;
    [messageLabel setContentHuggingPriority:NSLayoutPriorityDefaultLow
                             forOrientation:NSLayoutConstraintOrientationHorizontal];
    [messageLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                           forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.messageLabel = messageLabel;

    NSStackView *stack = [NSStackView stackViewWithViews:@[iconView, messageLabel]];
    stack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    stack.alignment = NSLayoutAttributeTop;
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

    // 先在卡片形状周围画柔和的外发光，再画半透明底和描边，颜色都来自当前色调。
    NSColor *accent = [CWToneStyle accentColorForTone:self.tone];
    NSShadow *glow = [[NSShadow alloc] init];
    glow.shadowColor = [accent colorWithAlphaComponent:0.9];
    glow.shadowBlurRadius = 10;
    glow.shadowOffset = NSMakeSize(0, 0);

    [NSGraphicsContext saveGraphicsState];
    [glow set];
    [[CWToneStyle translucentBackgroundColorForTone:self.tone] setFill];
    [path fill];
    [NSGraphicsContext restoreGraphicsState];

    [accent setStroke];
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
        MAX(width - 2 * (CWCardGlowMargin + CWCardContentInset) - CWCardIconSize - CWCardSpacing, 0);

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
