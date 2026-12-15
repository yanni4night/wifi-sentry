#import <Foundation/Foundation.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

@interface CWOverlayController : NSObject
- (void)updateWithSSID:(nullable NSString *)ssid
               message:(nullable NSString *)message
                  tone:(CWTone)tone
                  mode:(CWOverlayMode)mode;
- (void)hideAll;
@property (nonatomic, readonly) BOOL isShowingWarning;
@end

NS_ASSUME_NONNULL_END
