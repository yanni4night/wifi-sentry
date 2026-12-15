#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, CWWiFiStateKind) {
    CWWiFiStateKindWiFiOff = 0,
    CWWiFiStateKindNotConnected,
    CWWiFiStateKindConnected,
    CWWiFiStateKindUnavailable,
};

@interface CWWiFiState : NSObject
@property (nonatomic, readonly) CWWiFiStateKind kind;
@property (nonatomic, copy, readonly, nullable) NSString *ssid;
@property (nonatomic, copy, readonly) NSString *detail;
+ (instancetype)stateWithKind:(CWWiFiStateKind)kind
                        ssid:(nullable NSString *)ssid
                      detail:(NSString *)detail;
- (BOOL)isEqualToState:(CWWiFiState *)other;
@end

CWWiFiState *CWParseNetworksetupOutput(NSString * _Nullable output);

NS_ASSUME_NONNULL_END
