#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWDecision.h"

static void testParsesConnectedOutput(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"Current Wi-Fi Network: Studio-WiFi\n");
    CWAssertEqualIntegers(state.kind, CWWiFiStateKindConnected);
    CWAssertEqualObjects(state.ssid, @"Studio-WiFi");
}

static void testPreservesSpacesUnicodeAndCaseInSSID(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"Current Wi-Fi Network:  公司 Wi-Fi 🏢 \n");
    CWAssertEqualObjects(state.ssid, @" 公司 Wi-Fi 🏢 ");
}

static void testParsesLegacyAirPortPrefix(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"Current AirPort Network: Old\n");
    CWAssertEqualObjects(state.ssid, @"Old");
}

static void testEmptySSIDStaysConnected(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"Current Wi-Fi Network: \n");
    CWAssertEqualIntegers(state.kind, CWWiFiStateKindConnected);
    CWAssertEqualObjects(state.ssid, @"");
}

static void testParsesNotAssociated(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"You are not associated with an AirPort network.\n");
    CWAssertEqualIntegers(state.kind, CWWiFiStateKindNotConnected);
    CWAssertTrue(state.ssid == nil);
}

static void testUnrecognizedOutputIsUnavailable(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"networksetup: command failed\n");
    CWAssertEqualIntegers(state.kind, CWWiFiStateKindUnavailable);
    CWAssertEqualObjects(state.detail, @"networksetup: command failed");
}

static void testEmptyOutputIsUnavailable(void) {
    CWAssertEqualIntegers(CWParseNetworksetupOutput(@"").kind, CWWiFiStateKindUnavailable);
    CWAssertEqualIntegers(CWParseNetworksetupOutput(nil).kind, CWWiFiStateKindUnavailable);
}

static CWWiFiState *connectedState(NSString *ssid) {
    return [CWWiFiState stateWithKind:CWWiFiStateKindConnected ssid:ssid detail:@"已连接"];
}

static CWWiFiState *wifiOffState(void) {
    return [CWWiFiState stateWithKind:CWWiFiStateKindWiFiOff ssid:nil detail:@"Wi-Fi 已关闭"];
}

static void testMatchingIsExactAndCaseSensitive(void) {
    NSArray *networks = @[@"Corp-WiFi"];
    CWAssertTrue(CWIsNetworkMatched(@"Corp-WiFi", networks));
    CWAssertTrue(!CWIsNetworkMatched(@"corp-wifi", networks));
    CWAssertTrue(!CWIsNetworkMatched(@"Corp-WiFi ", networks));
    CWAssertTrue(!CWIsNetworkMatched(@" Corp-WiFi", networks));
    CWAssertTrue(!CWIsNetworkMatched(nil, networks));
}

static void testEmptyNetworkListNeverMatches(void) {
    CWAssertTrue(!CWIsNetworkMatched(@"Corp-WiFi", @[]));
    CWAssertTrue(!CWShouldShowWarning(connectedState(@"Corp-WiFi"), @[]));
}

static void testWarningHidesWhenNetworkChangesOrWiFiTurnsOff(void) {
    NSArray *networks = @[@"Corp-WiFi"];
    CWAssertTrue(CWShouldShowWarning(connectedState(@"Corp-WiFi"), networks));
    CWAssertTrue(!CWShouldShowWarning(connectedState(@"Home"), networks));
    CWAssertTrue(!CWShouldShowWarning(wifiOffState(), networks));
    CWAssertTrue(!CWShouldShowWarning([CWWiFiState stateWithKind:CWWiFiStateKindNotConnected ssid:nil detail:@"未连接"], networks));
    CWAssertTrue(!CWShouldShowWarning([CWWiFiState stateWithKind:CWWiFiStateKindUnavailable ssid:nil detail:@"无法读取"], networks));
}

static void testAddingNetworksRejectsEmptyAndDeduplicates(void) {
    NSArray *networks = CWNetworksByAddingNetwork(@[], @"");
    CWAssertEqualIntegers(networks.count, 0);

    networks = CWNetworksByAddingNetwork(@[], @"Corp-WiFi");
    networks = CWNetworksByAddingNetwork(networks, @"Corp-WiFi");
    CWAssertEqualIntegers(networks.count, 1);

    networks = CWNetworksByAddingNetwork(networks, @"Corp-WiFi ");
    CWAssertEqualIntegers(networks.count, 2);
    CWAssertEqualObjects(networks[1], @"Corp-WiFi ");
}

static void testRemovingNetworkByIndex(void) {
    NSArray *networks = @[@"A", @"B", @"C"];
    CWAssertEqualObjects(CWNetworksByRemovingNetworkAtIndex(networks, 1), (@[@"A", @"C"]));
    CWAssertEqualObjects(CWNetworksByRemovingNetworkAtIndex(networks, 99), networks);
}

static void testMessageValidation(void) {
    CWAssertTrue(!CWIsValidMessage(@""));
    CWAssertTrue(!CWIsValidMessage(@"   \n\t"));
    CWAssertTrue(CWIsValidMessage(@"注意网络安全"));

    NSString *tooLong = [@"" stringByPaddingToLength:CWMaxMessageLength + 1 withString:@"a" startingAtIndex:0];
    CWAssertTrue(!CWIsValidMessage(tooLong));
    CWAssertTrue(CWIsValidMessage([tooLong substringToIndex:CWMaxMessageLength]));
}

static void testDisplayMessageFallsBack(void) {
    CWAssertEqualObjects(CWDisplayMessage(@"  "), CWDefaultWarningMessage);
    CWAssertEqualObjects(CWDisplayMessage(@"自定义"), @"自定义");
}

static void testModeStringRoundTrip(void) {
    CWOverlayMode parsed = CWOverlayModeCard;
    CWAssertTrue(CWOverlayModeFromString(CWOverlayModeToString(CWOverlayModeBanner), &parsed));
    CWAssertEqualIntegers(parsed, CWOverlayModeBanner);
    CWAssertTrue(CWOverlayModeFromString(@"card", &parsed));
    CWAssertEqualIntegers(parsed, CWOverlayModeCard);
    CWAssertTrue(CWOverlayModeFromString(@"border", &parsed));
    CWAssertEqualIntegers(parsed, CWOverlayModeBorder);
    CWAssertTrue(!CWOverlayModeFromString(@"unknown", &parsed));
    CWAssertEqualIntegers(parsed, CWOverlayModeBorder); // 失败时不写 out 参数
}

void CWRunDecisionTests(void) {
    testParsesConnectedOutput();
    testPreservesSpacesUnicodeAndCaseInSSID();
    testParsesLegacyAirPortPrefix();
    testEmptySSIDStaysConnected();
    testParsesNotAssociated();
    testUnrecognizedOutputIsUnavailable();
    testEmptyOutputIsUnavailable();
    testMatchingIsExactAndCaseSensitive();
    testEmptyNetworkListNeverMatches();
    testWarningHidesWhenNetworkChangesOrWiFiTurnsOff();
    testAddingNetworksRejectsEmptyAndDeduplicates();
    testRemovingNetworkByIndex();
    testMessageValidation();
    testDisplayMessageFallsBack();
    testModeStringRoundTrip();
}
