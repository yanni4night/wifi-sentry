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

typedef NS_ENUM(NSInteger, CWTone) {
    CWToneRed = 0, CWToneOrange, CWToneAmber, CWToneBlue,
    CWTonePurple, CWToneGreen, CWToneGraphite,
};

extern const NSUInteger CWMaxMessageTextLength; // 200
extern NSString * const CWDefaultMessageText;
// @"当前网络 {WIFI_NAME}：请勿登录个人账号、传输敏感资料或进行敏感操作。"

@interface CWMessage : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *text;
+ (instancetype)messageWithIdentifier:(NSString *)identifier text:(NSString *)text;
@end

@interface CWNetworkEntry : NSObject
@property (nonatomic, copy, readonly) NSString *ssid;
@property (nonatomic, copy, readonly) NSString *messageID;
@property (nonatomic, readonly) CWTone tone;
+ (instancetype)entryWithSSID:(NSString *)ssid messageID:(NSString *)messageID tone:(CWTone)tone;
@end

NSString *CWRenderMessage(NSString *template, NSString *ssid);
BOOL CWIsValidMessageText(NSString * _Nullable text);
NSString *CWToneToString(CWTone tone);
BOOL CWToneFromString(NSString *string, CWTone *outTone);
CWNetworkEntry * _Nullable CWMatchedNetworkEntry(NSString * _Nullable ssid, NSArray<CWNetworkEntry *> *entries);
CWMessage * _Nullable CWMessageWithIdentifier(NSArray<CWMessage *> *messages, NSString *identifier);
NSArray<CWNetworkEntry *> *CWNetworkEntriesByAddingSSID(NSArray<CWNetworkEntry *> *entries, NSString *ssid, NSString *defaultMessageID);
NSArray<CWNetworkEntry *> *CWNetworkEntriesByRemovingIndex(NSArray<CWNetworkEntry *> *entries, NSUInteger index);

NSString *CWOverlayModeToString(CWOverlayMode mode);
BOOL CWOverlayModeFromString(NSString *string, CWOverlayMode *outMode);

NS_ASSUME_NONNULL_END
