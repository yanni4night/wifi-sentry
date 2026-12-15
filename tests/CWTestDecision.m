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

void CWRunDecisionTests(void) {
    testParsesConnectedOutput();
    testPreservesSpacesUnicodeAndCaseInSSID();
    testParsesLegacyAirPortPrefix();
    testEmptySSIDStaysConnected();
    testParsesNotAssociated();
    testUnrecognizedOutputIsUnavailable();
    testEmptyOutputIsUnavailable();
}
