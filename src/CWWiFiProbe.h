#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@protocol CWWiFiProbe <NSObject>
- (nullable NSString *)interfaceName;
- (BOOL)isPowerOn;
- (nullable NSString *)readSSIDOutputForInterface:(NSString *)interfaceName;
@end

@interface CWSystemWiFiProbe : NSObject <CWWiFiProbe>
@end

NS_ASSUME_NONNULL_END
