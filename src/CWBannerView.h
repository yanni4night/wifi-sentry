#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface CWBannerView : NSView
- (instancetype)initWithSSID:(NSString *)ssid message:(NSString *)message;
- (CGFloat)fittingHeightForWidth:(CGFloat)width;
@end

NS_ASSUME_NONNULL_END
