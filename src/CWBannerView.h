#import <AppKit/AppKit.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

/// 屏幕顶部横幅样式的警告视图：图标 + 渲染后的文案，配色由色调决定。
@interface CWBannerView : NSView
- (instancetype)initWithMessage:(NSString *)message tone:(CWTone)tone;
- (CGFloat)fittingHeightForWidth:(CGFloat)width;
@end

NS_ASSUME_NONNULL_END
