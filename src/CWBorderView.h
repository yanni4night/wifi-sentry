#import <AppKit/AppKit.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

/// 屏幕描边 + 顶部警示牌的纯展示视图。
///
/// 全屏透明的点击穿透层：沿 `window.screen.visibleFrame` 四边绘制描边和
/// 向内渐变的光晕，并在可用区域顶部居中放置紧凑警示牌。不绘制任何可交互控件。
@interface CWBorderView : NSView
- (instancetype)initWithMessage:(NSString *)message tone:(CWTone)tone;
/// 淡化描边（鼠标靠近屏幕边缘时使用）；顶部警示牌保持可见。
@property (nonatomic) BOOL peeking;
/// 警示牌在窗口坐标系中的区域，用于鼠标悬停时进一步淡化。
- (NSRect)hoverRegionInWindow;
@end

NS_ASSUME_NONNULL_END
