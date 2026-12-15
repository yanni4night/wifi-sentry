#import <AppKit/AppKit.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

/// 悬浮警示卡片的纯展示视图：图标 + 渲染后的文案，配色由色调决定。
///
/// 视图四周带有一圈透明外边距用于绘制发光阴影，可见卡片（圆角、描边）
/// 位于该外边距之内。控制器用 `glowMargin` 把可见卡片放在屏幕上的目标位置。
@interface CWCardView : NSView
/// 可见卡片四周用于发光阴影的透明外边距。
+ (CGFloat)glowMargin;
- (instancetype)initWithMessage:(NSString *)message tone:(CWTone)tone;
/// `width` 是可见卡片宽度；返回值是可见卡片高度（不含发光外边距）。
- (CGFloat)fittingHeightForWidth:(CGFloat)width;
@end

NS_ASSUME_NONNULL_END
