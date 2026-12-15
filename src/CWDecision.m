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
