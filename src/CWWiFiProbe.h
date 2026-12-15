#import <Foundation/Foundation.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

@protocol CWWiFiProbe <NSObject>
- (nullable NSString *)interfaceName;
- (BOOL)isPowerOn;
- (CWWiFiSecurity)security;
- (nullable NSString *)readSSIDOutputForInterface:(NSString *)interfaceName;
@end

@interface CWSystemWiFiProbe : NSObject <CWWiFiProbe>
@end

NS_ASSUME_NONNULL_END
