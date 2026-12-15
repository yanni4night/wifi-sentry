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

typedef NS_ENUM(NSInteger, CWOverlayMode) {
    CWOverlayModeBanner = 0,
    CWOverlayModeCard,
    CWOverlayModeBorder,
};

extern NSString * const CWDefaultWarningMessage;
extern const NSUInteger CWMaxMessageLength; // 120

BOOL CWIsNetworkMatched(NSString * _Nullable ssid, NSArray<NSString *> *networks);
BOOL CWShouldShowWarning(CWWiFiState *state, NSArray<NSString *> *networks);
NSArray<NSString *> *CWNetworksByAddingNetwork(NSArray<NSString *> *networks, NSString *network);
NSArray<NSString *> *CWNetworksByRemovingNetworkAtIndex(NSArray<NSString *> *networks, NSUInteger index);
BOOL CWIsValidMessage(NSString *message);
NSString *CWDisplayMessage(NSString *message);
NSString *CWOverlayModeToString(CWOverlayMode mode);
BOOL CWOverlayModeFromString(NSString *string, CWOverlayMode *outMode);

NS_ASSUME_NONNULL_END
