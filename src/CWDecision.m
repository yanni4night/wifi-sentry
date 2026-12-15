#import "CWDecision.h"

@interface CWWiFiState ()
@property (nonatomic, readwrite) CWWiFiStateKind kind;
@property (nonatomic, copy, readwrite, nullable) NSString *ssid;
@property (nonatomic, copy, readwrite) NSString *detail;
@end

@implementation CWWiFiState

+ (instancetype)stateWithKind:(CWWiFiStateKind)kind
                        ssid:(nullable NSString *)ssid
                      detail:(NSString *)detail {
    CWWiFiState *state = [[self alloc] init];
    state.kind = kind;
    state.ssid = ssid;
    state.detail = detail;
    return state;
}

- (BOOL)isEqualToState:(CWWiFiState *)other {
    if (other == nil) {
        return NO;
    }
    if (self.kind != other.kind) {
        return NO;
    }
    BOOL ssidEqual = (self.ssid == other.ssid) || [self.ssid isEqualToString:other.ssid];
    if (!ssidEqual) {
        return NO;
    }
    return (self.detail == other.detail) || [self.detail isEqualToString:other.detail];
}

@end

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

NSString * const CWDefaultWarningMessage = @"当前网络需要特别注意安全：请勿登录个人账号、传输敏感资料或进行敏感操作。";
const NSUInteger CWMaxMessageLength = 120;

BOOL CWIsNetworkMatched(NSString * _Nullable ssid, NSArray<NSString *> *networks) {
    return ssid != nil && [networks containsObject:ssid];
}

BOOL CWShouldShowWarning(CWWiFiState *state, NSArray<NSString *> *networks) {
    return state.kind == CWWiFiStateKindConnected && CWIsNetworkMatched(state.ssid, networks);
}

NSArray<NSString *> *CWNetworksByAddingNetwork(NSArray<NSString *> *networks, NSString *network) {
    if (network.length == 0 || [networks containsObject:network]) {
        return networks;
    }
    return [networks arrayByAddingObject:network];
}

NSArray<NSString *> *CWNetworksByRemovingNetworkAtIndex(NSArray<NSString *> *networks, NSUInteger index) {
    if (index >= networks.count) {
        return networks;
    }
    NSMutableArray<NSString *> *result = [networks mutableCopy];
    [result removeObjectAtIndex:index];
    return result;
}

BOOL CWIsValidMessage(NSString *message) {
    if (message == nil) {
        return NO;
    }
    NSString *trimmed = [message stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return trimmed.length > 0 && message.length <= CWMaxMessageLength;
}

NSString *CWDisplayMessage(NSString *message) {
    return CWIsValidMessage(message) ? message : CWDefaultWarningMessage;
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
