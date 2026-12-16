#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, CWWiFiStateKind) {
    CWWiFiStateKindWiFiOff = 0,
    CWWiFiStateKindNotConnected,
    CWWiFiStateKindConnected,
    CWWiFiStateKindUnavailable,
};

typedef NS_ENUM(NSInteger, CWWiFiSecurity) {
    CWWiFiSecurityUnknown = 0,
    CWWiFiSecurityOpen,
    CWWiFiSecurityWEP,
    CWWiFiSecurityOWE,
    CWWiFiSecurityWPA,
    CWWiFiSecurityWPA2,
    CWWiFiSecurityWPA3,
    CWWiFiSecurityEnterprise,
};

NSString *CWWiFiSecurityDisplayName(CWWiFiSecurity security);
BOOL CWSecurityIsInsecure(CWWiFiSecurity security, BOOL treatWEPAsInsecure);

@interface CWWiFiState : NSObject
@property (nonatomic, readonly) CWWiFiStateKind kind;
@property (nonatomic, copy, readonly, nullable) NSString *ssid;
@property (nonatomic, readonly) CWWiFiSecurity security;
@property (nonatomic, copy, readonly) NSString *detail;
+ (instancetype)stateWithKind:(CWWiFiStateKind)kind
                        ssid:(nullable NSString *)ssid
                      detail:(NSString *)detail;
+ (instancetype)stateWithKind:(CWWiFiStateKind)kind
                        ssid:(nullable NSString *)ssid
                    security:(CWWiFiSecurity)security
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
extern NSString * const CWDefaultOpenNetworkMessageText;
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

@interface CWOpenNetworkRule : NSObject
@property (nonatomic) BOOL enabled;
@property (nonatomic, copy) NSString *messageID;
@property (nonatomic) CWTone tone;
@property (nonatomic) BOOL treatWEPAsInsecure;
+ (instancetype)defaultRuleWithMessageID:(NSString *)messageID;
@end

@interface CWWarningSelection : NSObject
@property (nonatomic, copy, readonly) NSString *messageTemplate;
@property (nonatomic, readonly) CWTone tone;
@end

CWWarningSelection * _Nullable CWSelectWarning(CWWiFiState *state,
                                               NSArray<CWNetworkEntry *> *networks,
                                               NSArray<CWMessage *> *messages,
                                               CWOpenNetworkRule *openRule);

NSString *CWRenderMessage(NSString *template, NSString *ssid);
/// 渲染警告正文：结果去掉空白后为空时（例如文案只有 {WIFI_NAME} 而网络名为空），回退到默认文案。
NSString *CWRenderWarningMessage(NSString *template, NSString *ssid);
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
