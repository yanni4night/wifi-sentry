#import <AppKit/AppKit.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

/// 警告色调的统一配色：强调色、承载白字的深色背景、中文名与菜单色块。
/// 设置窗口的色调下拉与覆盖层视图共用这一处定义。
@interface CWToneStyle : NSObject
+ (NSColor *)accentColorForTone:(CWTone)tone;
+ (NSColor *)backgroundColorForTone:(CWTone)tone;
/// 半透明底色：能看清背后内容，同时保证白字可读。
+ (NSColor *)translucentBackgroundColorForTone:(CWTone)tone;
+ (NSString *)localizedNameForTone:(CWTone)tone;
+ (NSImage *)swatchImageForTone:(CWTone)tone;
@end

NS_ASSUME_NONNULL_END
