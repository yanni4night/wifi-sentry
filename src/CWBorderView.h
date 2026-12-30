#import <AppKit/AppKit.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

/// 屏幕描边 + 顶部警示牌的纯展示视图。
///
/// 全屏透明的点击穿透层：正常桌面下沿 `window.screen.visibleFrame` 四边绘制描边和
/// 向内渐变的光晕；当本屏被全屏应用占满（菜单栏与 Dock 隐藏）时改用整块 `screen.frame`，
/// 使描边贴到物理屏幕边缘。警示牌位于顶部居中。不绘制任何可交互控件。
@interface CWBorderView : NSView
- (instancetype)initWithMessage:(NSString *)message tone:(CWTone)tone;
/// 淡化描边（鼠标靠近屏幕边缘时使用）；顶部警示牌保持可见。
@property (nonatomic) BOOL peeking;
/// 警示牌在窗口坐标系中的区域，用于鼠标悬停时进一步淡化。
- (NSRect)hoverRegionInWindow;
/// 当前描边所在的屏幕区域：正常桌面为 visibleFrame，全屏应用覆盖时为整块 screen.frame。
- (NSRect)borderFrameInScreen;
/// 重新检测本屏是否被全屏应用覆盖；状态变化时更新描边范围并重绘。
- (void)refreshFullScreenCoverage;
@end

NS_ASSUME_NONNULL_END
