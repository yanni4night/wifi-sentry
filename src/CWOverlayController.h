#import <Foundation/Foundation.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

@interface CWOverlayController : NSObject
- (void)updateWithState:(CWWiFiState *)state
               networks:(NSArray<NSString *> *)networks
                   mode:(CWOverlayMode)mode
                message:(NSString *)message;
- (void)hideAll;
@property (nonatomic, readonly) BOOL isShowingWarning;
@end

NS_ASSUME_NONNULL_END
