#import "CWDecision.h"

@interface CWWiFiState ()
@property (nonatomic, readwrite) CWWiFiStateKind kind;
@property (nonatomic, copy, readwrite, nullable) NSString *ssid;
@property (nonatomic, readwrite) CWWiFiSecurity security;
@property (nonatomic, copy, readwrite) NSString *detail;
@end

@implementation CWWiFiState

+ (instancetype)stateWithKind:(CWWiFiStateKind)kind
                        ssid:(nullable NSString *)ssid
                      detail:(NSString *)detail {
    return [self stateWithKind:kind ssid:ssid security:CWWiFiSecurityUnknown detail:detail];
}

+ (instancetype)stateWithKind:(CWWiFiStateKind)kind
                        ssid:(nullable NSString *)ssid
                    security:(CWWiFiSecurity)security
                      detail:(NSString *)detail {
    CWWiFiState *state = [[self alloc] init];
    state.kind = kind;
    state.ssid = ssid;
    state.security = security;
    state.detail = detail;
    return state;
}

- (BOOL)isEqualToState:(CWWiFiState *)other {
    if (other == nil) {
        return NO;
    }
    if (self.kind != other.kind || self.security != other.security) {
        return NO;
    }
    BOOL ssidEqual = (self.ssid == other.ssid) || [self.ssid isEqualToString:other.ssid];
    if (!ssidEqual) {
        return NO;
    }
    return (self.detail == other.detail) || [self.detail isEqualToString:other.detail];
}

@end

NSString *CWWiFiSecurityDisplayName(CWWiFiSecurity security) {
    switch (security) {
        case CWWiFiSecurityOpen:
            return @"开放（无加密）";
        case CWWiFiSecurityWEP:
            return @"WEP（已不安全）";
        case CWWiFiSecurityOWE:
            return @"OWE（加密，无密码）";
        case CWWiFiSecurityWPA:
            return @"WPA";
        case CWWiFiSecurityWPA2:
            return @"WPA2";
        case CWWiFiSecurityWPA3:
            return @"WPA3";
        case CWWiFiSecurityEnterprise:
            return @"企业级";
        case CWWiFiSecurityUnknown:
            return @"安全类型未知";
    }
    return @"安全类型未知";
}

BOOL CWSecurityIsInsecure(CWWiFiSecurity security, BOOL treatWEPAsInsecure) {
    switch (security) {
        case CWWiFiSecurityOpen:
            return YES;
        case CWWiFiSecurityWEP:
            return treatWEPAsInsecure;
        default:
            // OWE 是加密的“增强开放网络”，Unknown 也不能谎报为开放或不安全。
            return NO;
    }
}

static NSString *CWLineWithoutCarriageReturn(NSString *line) {
    if ([line hasSuffix:@"\r"]) {
        return [line substringToIndex:line.length - 1];
    }
    return line;
}

static CWWiFiState *CWConnectedState(NSString *ssid) {
    NSString *detail = ssid.length > 0
        ? @"已连接"
        : @"已连接，但网络名称为空（可能是隐藏网络）";
    return [CWWiFiState stateWithKind:CWWiFiStateKindConnected ssid:ssid detail:detail];
}

CWWiFiState *CWParseNetworksetupOutput(NSString * _Nullable output) {
    static NSString *const kWiFiPrefix = @"Current Wi-Fi Network: ";
    static NSString *const kAirPortPrefix = @"Current AirPort Network: ";

    NSString *text = output ?: @"";
    NSArray<NSString *> *lines = [text componentsSeparatedByString:@"\n"];

    for (NSString *rawLine in lines) {
        NSString *line = CWLineWithoutCarriageReturn(rawLine);
        if ([line hasPrefix:kWiFiPrefix]) {
            return CWConnectedState([line substringFromIndex:kWiFiPrefix.length]);
        }
        if ([line hasPrefix:kAirPortPrefix]) {
            return CWConnectedState([line substringFromIndex:kAirPortPrefix.length]);
        }
    }

    NSString *lowercase = [text lowercaseString];
    if ([lowercase containsString:@"not associated"] || [lowercase containsString:@"not connected"]) {
        return [CWWiFiState stateWithKind:CWWiFiStateKindNotConnected
                                    ssid:nil
                                  detail:@"未连接到 Wi-Fi 网络"];
    }

    for (NSString *rawLine in lines) {
        NSString *line = [CWLineWithoutCarriageReturn(rawLine)
            stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (line.length > 0) {
            if (line.length > 200) {
                line = [line substringToIndex:200];
            }
            return [CWWiFiState stateWithKind:CWWiFiStateKindUnavailable ssid:nil detail:line];
        }
    }

    return [CWWiFiState stateWithKind:CWWiFiStateKindUnavailable
                                ssid:nil
                              detail:@"无法读取 Wi-Fi 名称"];
}

NSString * const CWDefaultMessageText = @"当前网络 {WIFI_NAME}：请勿登录个人账号、传输敏感资料或进行敏感操作。";
NSString * const CWDefaultOpenNetworkMessageText = @"你正在使用开放网络 {WIFI_NAME}：该网络未加密，请勿登录账号、传输敏感资料或进行支付。";
const NSUInteger CWMaxMessageTextLength = 200;

#pragma mark - Message model

@interface CWMessage ()
@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite) NSString *text;
@end

@implementation CWMessage

+ (instancetype)messageWithIdentifier:(NSString *)identifier text:(NSString *)text {
    CWMessage *message = [[self alloc] init];
    message.identifier = identifier;
    message.text = text;
    return message;
}

- (BOOL)isEqual:(id)object {
    if (self == object) {
        return YES;
    }
    if (![object isKindOfClass:[CWMessage class]]) {
        return NO;
    }
    CWMessage *other = object;
    return [self.identifier isEqualToString:other.identifier]
        && [self.text isEqualToString:other.text];
}

- (NSUInteger)hash {
    return self.identifier.hash ^ self.text.hash;
}

@end

#pragma mark - Network entry model

@interface CWNetworkEntry ()
@property (nonatomic, copy, readwrite) NSString *ssid;
@property (nonatomic, copy, readwrite) NSString *messageID;
@property (nonatomic, readwrite) CWTone tone;
@end

@implementation CWNetworkEntry

+ (instancetype)entryWithSSID:(NSString *)ssid messageID:(NSString *)messageID tone:(CWTone)tone {
    CWNetworkEntry *entry = [[self alloc] init];
    entry.ssid = ssid;
    entry.messageID = messageID;
    entry.tone = tone;
    return entry;
}

- (BOOL)isEqual:(id)object {
    if (self == object) {
        return YES;
    }
    if (![object isKindOfClass:[CWNetworkEntry class]]) {
        return NO;
    }
    CWNetworkEntry *other = object;
    return [self.ssid isEqualToString:other.ssid]
        && [self.messageID isEqualToString:other.messageID]
        && self.tone == other.tone;
}

- (NSUInteger)hash {
    return self.ssid.hash ^ self.messageID.hash ^ (NSUInteger)self.tone;
}

@end

#pragma mark - Open network rule

@implementation CWOpenNetworkRule

+ (instancetype)defaultRuleWithMessageID:(NSString *)messageID {
    CWOpenNetworkRule *rule = [[self alloc] init];
    rule.enabled = YES;
    rule.messageID = messageID;
    rule.tone = CWToneAmber;
    rule.treatWEPAsInsecure = YES;
    return rule;
}

@end

@interface CWWarningSelection ()
@property (nonatomic, copy, readwrite) NSString *messageTemplate;
@property (nonatomic, readwrite) CWTone tone;
@end

@implementation CWWarningSelection

+ (instancetype)selectionWithMessageTemplate:(NSString *)messageTemplate tone:(CWTone)tone {
    CWWarningSelection *selection = [[self alloc] init];
    selection.messageTemplate = messageTemplate;
    selection.tone = tone;
    return selection;
}

@end

static CWWarningSelection *CWSelectionForMessageID(NSArray<CWMessage *> *messages,
                                                   NSString *messageID,
                                                   CWTone tone) {
    CWMessage *message = CWMessageWithIdentifier(messages, messageID) ?: messages.firstObject;
    if (message == nil) {
        return nil;
    }
    return [CWWarningSelection selectionWithMessageTemplate:message.text tone:tone];
}

CWWarningSelection * _Nullable CWSelectWarning(CWWiFiState *state,
                                               NSArray<CWNetworkEntry *> *networks,
                                               NSArray<CWMessage *> *messages,
                                               CWOpenNetworkRule *openRule) {
    if (state.kind != CWWiFiStateKindConnected) {
        return nil;
    }
    // SSID 名单条目优先于开放网络规则。
    CWNetworkEntry *entry = CWMatchedNetworkEntry(state.ssid, networks);
    if (entry != nil) {
        return CWSelectionForMessageID(messages, entry.messageID, entry.tone);
    }
    if (openRule.enabled && CWSecurityIsInsecure(state.security, openRule.treatWEPAsInsecure)) {
        return CWSelectionForMessageID(messages, openRule.messageID, openRule.tone);
    }
    return nil;
}

#pragma mark - Rules

NSString *CWRenderMessage(NSString *template, NSString *ssid) {
    NSString *text = template ?: @"";
    return [text stringByReplacingOccurrencesOfString:@"{WIFI_NAME}" withString:ssid ?: @""];
}

NSString *CWRenderWarningMessage(NSString *template, NSString *ssid) {
    NSString *name = ssid ?: @"";
    NSString *rendered = CWRenderMessage(template, name);
    NSString *trimmed = [rendered stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        return CWRenderMessage(CWDefaultMessageText, name);
    }
    return rendered;
}

BOOL CWIsValidMessageText(NSString * _Nullable text) {
    if (text == nil) {
        return NO;
    }
    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return trimmed.length > 0 && text.length <= CWMaxMessageTextLength;
}

static NSArray<NSString *> *CWToneNames(void) {
    return @[@"red", @"orange", @"amber", @"blue", @"purple", @"green", @"graphite"];
}

NSString *CWToneToString(CWTone tone) {
    NSArray<NSString *> *names = CWToneNames();
    if (tone < 0 || (NSUInteger)tone >= names.count) {
        return names.firstObject;
    }
    return names[(NSUInteger)tone];
}

BOOL CWToneFromString(NSString *string, CWTone *outTone) {
    NSUInteger index = [CWToneNames() indexOfObject:string];
    if (index == NSNotFound) {
        return NO;
    }
    *outTone = (CWTone)index;
    return YES;
}

CWNetworkEntry * _Nullable CWMatchedNetworkEntry(NSString * _Nullable ssid, NSArray<CWNetworkEntry *> *entries) {
    if (ssid == nil) {
        return nil;
    }
    for (CWNetworkEntry *entry in entries) {
        if ([entry.ssid isEqualToString:ssid]) {
            return entry;
        }
    }
    return nil;
}

CWMessage * _Nullable CWMessageWithIdentifier(NSArray<CWMessage *> *messages, NSString *identifier) {
    for (CWMessage *message in messages) {
        if ([message.identifier isEqualToString:identifier]) {
            return message;
        }
    }
    return nil;
}

NSArray<CWNetworkEntry *> *CWNetworkEntriesByAddingSSID(NSArray<CWNetworkEntry *> *entries, NSString *ssid, NSString *defaultMessageID) {
    if (ssid.length == 0 || CWMatchedNetworkEntry(ssid, entries) != nil) {
        return entries;
    }
    return [entries arrayByAddingObject:[CWNetworkEntry entryWithSSID:ssid
                                                             messageID:defaultMessageID
                                                                  tone:CWToneRed]];
}

NSArray<CWNetworkEntry *> *CWNetworkEntriesByRemovingIndex(NSArray<CWNetworkEntry *> *entries, NSUInteger index) {
    if (index >= entries.count) {
        return entries;
    }
    NSMutableArray<CWNetworkEntry *> *result = [entries mutableCopy];
    [result removeObjectAtIndex:index];
    return result;
}

NSString *CWOverlayModeToString(CWOverlayMode mode) {
    switch (mode) {
        case CWOverlayModeBanner:
            return @"banner";
        case CWOverlayModeCard:
            return @"card";
        case CWOverlayModeBorder:
            return @"border";
    }
    return @"banner";
}

BOOL CWOverlayModeFromString(NSString *string, CWOverlayMode *outMode) {
    if ([string isEqualToString:@"banner"]) {
        *outMode = CWOverlayModeBanner;
        return YES;
    }
    if ([string isEqualToString:@"card"]) {
        *outMode = CWOverlayModeCard;
        return YES;
    }
    if ([string isEqualToString:@"border"]) {
        *outMode = CWOverlayModeBorder;
        return YES;
    }
    return NO;
}
