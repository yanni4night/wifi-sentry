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

static CWNetworkEntry *entry(NSString *ssid, NSString *messageID, CWTone tone) {
    return [CWNetworkEntry entryWithSSID:ssid messageID:messageID tone:tone];
}

static void testRendersWiFiNamePlaceholder(void) {
    CWAssertEqualObjects(CWRenderMessage(@"网络 {WIFI_NAME} 请注意", @"Corp-WiFi"),
                         @"网络 Corp-WiFi 请注意");
    CWAssertEqualObjects(CWRenderMessage(@"{WIFI_NAME}-{WIFI_NAME}", @"A"), @"A-A");
    CWAssertEqualObjects(CWRenderMessage(@"无占位符", @"A"), @"无占位符");
    CWAssertEqualObjects(CWRenderMessage(@"未知 {OTHER} 占位", @"A"), @"未知 {OTHER} 占位");
    // 替换只做一遍，不递归
    CWAssertEqualObjects(CWRenderMessage(@"网络 {WIFI_NAME}", @"{WIFI_NAME}"), @"网络 {WIFI_NAME}");
    // SSID 中的正则/替换特殊字符按字面处理
    CWAssertEqualObjects(CWRenderMessage(@"网络 {WIFI_NAME}", @"A$\\{B}"), @"网络 A$\\{B}");
}

static void testWarningMessageFallsBackWhenRenderedTextIsBlank(void) {
    // 隐藏网络（空 SSID）下，只含占位符的文案会渲染为空：警告正文必须回退到默认文案。
    CWAssertEqualObjects(CWRenderWarningMessage(@"{WIFI_NAME}", @""),
                         CWRenderMessage(CWDefaultMessageText, @""));
    CWAssertEqualObjects(CWRenderWarningMessage(@"  \n", @""),
                         CWRenderMessage(CWDefaultMessageText, @""));
    CWAssertTrue(CWRenderWarningMessage(@"{WIFI_NAME}", @"").length > 0);
    // SSID 非空时正常渲染，不触发回退。
    CWAssertEqualObjects(CWRenderWarningMessage(@"{WIFI_NAME}", @"Studio-WiFi"), @"Studio-WiFi");
    CWAssertEqualObjects(CWRenderWarningMessage(@"网络 {WIFI_NAME} 请注意", @"Corp-WiFi"),
                         @"网络 Corp-WiFi 请注意");
}

static void testMessageTextValidation(void) {
    CWAssertTrue(!CWIsValidMessageText(nil));
    CWAssertTrue(!CWIsValidMessageText(@"   \n\t"));
    CWAssertTrue(CWIsValidMessageText(@"注意网络安全"));
    NSString *tooLong = [@"" stringByPaddingToLength:CWMaxMessageTextLength + 1
                                          withString:@"a" startingAtIndex:0];
    CWAssertTrue(!CWIsValidMessageText(tooLong));
    CWAssertTrue(CWIsValidMessageText([tooLong substringToIndex:CWMaxMessageTextLength]));
}

static void testToneStringRoundTrip(void) {
    CWTone parsed = CWToneGreen;
    CWAssertTrue(CWToneFromString(CWToneToString(CWToneRed), &parsed));
    CWAssertEqualIntegers(parsed, CWToneRed);
    CWAssertTrue(CWToneFromString(@"blue", &parsed));
    CWAssertEqualIntegers(parsed, CWToneBlue);
    CWAssertTrue(CWToneFromString(@"graphite", &parsed));
    CWAssertEqualIntegers(parsed, CWToneGraphite);
    CWAssertTrue(!CWToneFromString(@"pink", &parsed));
    CWAssertEqualIntegers(parsed, CWToneGraphite); // 失败时不写 out 参数
}

static void testMatchingUsesExactCaseSensitiveSSID(void) {
    NSArray *entries = @[entry(@"Corp-WiFi", @"m1", CWToneRed)];
    CWAssertTrue(CWMatchedNetworkEntry(@"Corp-WiFi", entries) != nil);
    CWAssertTrue(CWMatchedNetworkEntry(@"corp-wifi", entries) == nil);
    CWAssertTrue(CWMatchedNetworkEntry(@"Corp-WiFi ", entries) == nil);
    CWAssertTrue(CWMatchedNetworkEntry(nil, entries) == nil);
    CWAssertTrue(CWMatchedNetworkEntry(@"Corp-WiFi", @[]) == nil);
}

static void testAddingAndRemovingEntries(void) {
    NSArray<CWNetworkEntry *> *entries = CWNetworkEntriesByAddingSSID(@[], @"", @"m1");
    CWAssertEqualIntegers(entries.count, 0);

    entries = CWNetworkEntriesByAddingSSID(@[], @"Corp", @"m1");
    entries = CWNetworkEntriesByAddingSSID(entries, @"Corp", @"m2");
    CWAssertEqualIntegers(entries.count, 1);
    CWAssertEqualObjects(entries[0].messageID, @"m1");
    CWAssertEqualIntegers(entries[0].tone, CWToneRed);

    entries = CWNetworkEntriesByAddingSSID(entries, @"Home", @"m2");
    CWAssertEqualIntegers(entries.count, 2);
    CWAssertEqualObjects(CWNetworkEntriesByRemovingIndex(entries, 0).firstObject.ssid, @"Home");
    CWAssertEqualIntegers(CWNetworkEntriesByRemovingIndex(entries, 99).count, 2);
}

static void testModelEquality(void) {
    CWAssertEqualObjects(entry(@"A", @"m1", CWToneBlue), entry(@"A", @"m1", CWToneBlue));
    CWAssertTrue(![entry(@"A", @"m1", CWToneBlue) isEqual:entry(@"A", @"m1", CWToneRed)]);
    CWMessage *m1 = [CWMessage messageWithIdentifier:@"m1" text:@"x"];
    CWMessage *m2 = [CWMessage messageWithIdentifier:@"m1" text:@"x"];
    CWMessage *m3 = [CWMessage messageWithIdentifier:@"m1" text:@"y"];
    CWAssertEqualObjects(m1, m2);
    CWAssertTrue(![m1 isEqual:m3]);
}

static void testMessageLookup(void) {
    NSArray *messages = @[[CWMessage messageWithIdentifier:@"m1" text:@"a"],
                          [CWMessage messageWithIdentifier:@"m2" text:@"b"]];
    CWAssertEqualObjects(CWMessageWithIdentifier(messages, @"m2").text, @"b");
    CWAssertTrue(CWMessageWithIdentifier(messages, @"missing") == nil);
}

static void testSecurityClassification(void) {
    CWAssertTrue(CWSecurityIsInsecure(CWWiFiSecurityOpen, NO));
    CWAssertTrue(CWSecurityIsInsecure(CWWiFiSecurityOpen, YES));
    CWAssertTrue(!CWSecurityIsInsecure(CWWiFiSecurityWEP, NO));
    CWAssertTrue(CWSecurityIsInsecure(CWWiFiSecurityWEP, YES));
    CWAssertTrue(!CWSecurityIsInsecure(CWWiFiSecurityWPA2, YES));
    CWAssertTrue(!CWSecurityIsInsecure(CWWiFiSecurityOWE, YES));
    CWAssertTrue(!CWSecurityIsInsecure(CWWiFiSecurityUnknown, YES));
}

static void testSelectsWarningBySSIDThenOpenRule(void) {
    NSArray *messages = @[[CWMessage messageWithIdentifier:@"m1" text:@"默认"],
                          [CWMessage messageWithIdentifier:@"m2" text:@"开放"]];
    CWOpenNetworkRule *rule = [CWOpenNetworkRule defaultRuleWithMessageID:@"m2"];
    rule.tone = CWToneAmber;
    CWWiFiState *openState = [CWWiFiState stateWithKind:CWWiFiStateKindConnected
                                                   ssid:@"Cafe"
                                               security:CWWiFiSecurityOpen
                                                 detail:@"已连接"];

    CWWarningSelection *selection = CWSelectWarning(openState, @[], messages, rule);
    CWAssertEqualObjects(selection.messageTemplate, @"开放");
    CWAssertEqualIntegers(selection.tone, CWToneAmber);

    NSArray *networks = @[[CWNetworkEntry entryWithSSID:@"Cafe" messageID:@"m1" tone:CWToneBlue]];
    selection = CWSelectWarning(openState, networks, messages, rule);
    CWAssertEqualObjects(selection.messageTemplate, @"默认");
    CWAssertEqualIntegers(selection.tone, CWToneBlue);

    rule.enabled = NO;
    CWAssertTrue(CWSelectWarning(openState, @[], messages, rule) == nil);
    rule.enabled = YES;

    CWWiFiState *secureState = [CWWiFiState stateWithKind:CWWiFiStateKindConnected
                                                    ssid:@"Home"
                                                security:CWWiFiSecurityWPA2
                                                  detail:@"已连接"];
    CWAssertTrue(CWSelectWarning(secureState, @[], messages, rule) == nil);
}

static void testOpenRuleRequiresConnectedState(void) {
    NSArray *messages = @[[CWMessage messageWithIdentifier:@"m1" text:@"x"]];
    CWOpenNetworkRule *rule = [CWOpenNetworkRule defaultRuleWithMessageID:@"m1"];
    CWWiFiState *offState = [CWWiFiState stateWithKind:CWWiFiStateKindWiFiOff
                                                 ssid:nil
                                             security:CWWiFiSecurityUnknown
                                               detail:@"Wi-Fi 已关闭"];
    CWAssertTrue(CWSelectWarning(offState, @[], messages, rule) == nil);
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
    testRendersWiFiNamePlaceholder();
    testWarningMessageFallsBackWhenRenderedTextIsBlank();
    testMessageTextValidation();
    testToneStringRoundTrip();
    testMatchingUsesExactCaseSensitiveSSID();
    testAddingAndRemovingEntries();
    testModelEquality();
    testMessageLookup();
    testModeStringRoundTrip();
    testSecurityClassification();
    testSelectsWarningBySSIDThenOpenRule();
    testOpenRuleRequiresConnectedState();
}
