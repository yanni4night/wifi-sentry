#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWConfigStore.h"

static NSURL *makeTempDirectory(void) {
    NSString *name = [NSString stringWithFormat:@"corp-wifi-warn-%@", NSUUID.UUID.UUIDString];
    NSURL *url = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
    [[NSFileManager defaultManager] createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:NULL];
    return url;
}

static void writeJSON(NSDictionary *json, NSURL *directory) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:NULL];
    [data writeToURL:[directory URLByAppendingPathComponent:@"config.json"] atomically:YES];
}

static NSDictionary *readJSON(NSURL *directory) {
    NSData *data = [NSData dataWithContentsOfURL:[directory URLByAppendingPathComponent:@"config.json"]];
    return [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
}

static void testMissingConfigReturnsDefaults(void) {
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:makeTempDirectory()];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.messages.count, 2);
    CWAssertEqualObjects(config.messages[0].text, CWDefaultMessageText);
    CWAssertEqualObjects(config.messages[1].text, CWDefaultOpenNetworkMessageText);
    // 开放网络默认使用自己那条独立文案，而不是通用文案。
    CWAssertEqualObjects(config.openNetwork.messageID, config.messages[1].identifier);
    CWAssertEqualIntegers(config.networks.count, 0);
    CWAssertEqualIntegers(config.mode, CWOverlayModeBanner);
    CWAssertEqualObjects(store.lastLoadWarning, @"");
}

static void testMigratesVersion1Config(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @1, @"networks": @[@"A", @"B "],
                 @"mode": @"border", @"message": @"旧文案" }, directory);
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.messages.count, 2);
    CWAssertEqualObjects(config.messages[0].text, CWDefaultMessageText);
    CWAssertEqualObjects(config.messages[1].text, CWDefaultOpenNetworkMessageText);
    CWAssertEqualIntegers(config.networks.count, 2);
    CWAssertEqualObjects(config.networks[0].ssid, @"A");
    CWAssertEqualObjects(config.networks[1].ssid, @"B ");
    CWAssertEqualObjects(config.networks[0].messageID, config.messages[0].identifier);
    CWAssertEqualIntegers(config.networks[0].tone, CWToneRed);
    CWAssertEqualIntegers(config.mode, CWOverlayModeBorder);
    CWAssertEqualObjects(store.lastLoadWarning, @"");
}

static void testMigrationWritesBackV2(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @1, @"networks": @[@"A"], @"mode": @"card" }, directory);
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    (void)[store loadConfig];
    CWAssertEqualIntegers([readJSON(directory)[@"version"] integerValue], 2);
}

static void testCleansMessagesAndNetworks(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{
        @"version": @2, @"mode": @"card",
        @"messages": @[
            @{ @"id": @"m1", @"text": @"注意 {WIFI_NAME}" },
            @{ @"id": @"m1", @"text": @"重复 id" },
            @{ @"id": @"", @"text": @"空 id" },
            @{ @"id": @"m2", @"text": @"   " },
        ],
        @"networks": @[
            @{ @"ssid": @"A", @"messageID": @"missing", @"tone": @"bogus" },
            @{ @"ssid": @"A", @"messageID": @"m1", @"tone": @"blue" },
            @{ @"ssid": @"", @"messageID": @"m1", @"tone": @"red" },
            @{ @"ssid": @"B", @"messageID": @"m1", @"tone": @"green" },
        ],
    }, directory);
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.messages.count, 1);
    CWAssertEqualObjects(config.messages[0].identifier, @"m1");
    CWAssertEqualIntegers(config.networks.count, 2);
    CWAssertEqualObjects(config.networks[0].ssid, @"A");
    CWAssertEqualObjects(config.networks[0].messageID, @"m1");
    CWAssertEqualIntegers(config.networks[0].tone, CWToneRed);
    CWAssertEqualObjects(config.networks[1].ssid, @"B");
    CWAssertEqualIntegers(config.networks[1].tone, CWToneGreen);
    CWAssertEqualIntegers(config.mode, CWOverlayModeCard);
}

static void testEmptyMessagesGetDefault(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @2, @"messages": @[],
                 @"networks": @[@{ @"ssid": @"A", @"messageID": @"gone", @"tone": @"blue" }] },
              directory);
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.messages.count, 1);
    CWAssertEqualObjects(config.networks[0].messageID, config.messages[0].identifier);
}

static void testRoundTripV2AndPermissions(void) {
    NSURL *directory = makeTempDirectory();
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [CWConfig defaultConfig];
    config.mode = CWOverlayModeBorder;
    config.messages = @[[CWMessage messageWithIdentifier:@"m1" text:@"自定义 {WIFI_NAME}"],
                        [CWMessage messageWithIdentifier:@"m2" text:@"第二条"]];
    config.networks = @[[CWNetworkEntry entryWithSSID:@"Corp-WiFi" messageID:@"m2" tone:CWTonePurple],
                        [CWNetworkEntry entryWithSSID:@"Home " messageID:@"m1" tone:CWToneGreen]];
    NSError *error = nil;
    CWAssertTrue([store saveConfig:config error:&error]);

    CWConfig *loaded = [store loadConfig];
    CWAssertEqualIntegers(loaded.mode, CWOverlayModeBorder);
    CWAssertEqualObjects(loaded.messages, config.messages);
    CWAssertEqualObjects(loaded.networks, config.networks);

    NSDictionary *fileAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:store.configFileURL.path error:NULL];
    CWAssertEqualIntegers((NSInteger)[fileAttributes[NSFilePosixPermissions] unsignedLongValue], 0600);
    NSDictionary *directoryAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:directory.path error:NULL];
    CWAssertEqualIntegers((NSInteger)[directoryAttributes[NSFilePosixPermissions] unsignedLongValue], 0700);
}

static void testUnknownModeIsSanitized(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @2, @"mode": @"bogus", @"messages": @[] }, directory);
    CWConfig *config = [[[CWConfigStore alloc] initWithDirectoryURL:directory] loadConfig];
    CWAssertEqualIntegers(config.mode, CWOverlayModeBanner);
}

static void testCorruptJSONIsBackedUp(void) {
    NSURL *directory = makeTempDirectory();
    NSURL *file = [directory URLByAppendingPathComponent:@"config.json"];
    [[@"{not json" dataUsingEncoding:NSUTF8StringEncoding] writeToURL:file atomically:YES];

    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.networks.count, 0);
    CWAssertTrue(store.lastLoadWarning.length > 0);

    NSString *backupName = nil;
    for (NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:directory.path error:NULL]) {
        if ([name hasPrefix:@"config.json.corrupt-"]) backupName = name;
    }
    CWAssertTrue(backupName != nil);
    if (backupName != nil) {
        NSString *backupContent = [NSString stringWithContentsOfFile:[directory URLByAppendingPathComponent:backupName].path
                                                           encoding:NSUTF8StringEncoding error:NULL];
        CWAssertEqualObjects(backupContent, @"{not json");
    }
}

static void testWrongNetworksTypeIsCorrupt(void) {
    NSURL *directory = makeTempDirectory();
    NSDictionary *json = @{ @"version": @1, @"networks": @"not-an-array", @"mode": @"banner" };
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:NULL];
    [data writeToURL:[directory URLByAppendingPathComponent:@"config.json"] atomically:YES];

    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.networks.count, 0);
    CWAssertTrue(store.lastLoadWarning.length > 0);
}

static void testOpenNetworkRuleDefaultsAndRoundTrip(void) {
    NSURL *directory = makeTempDirectory();
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [CWConfig defaultConfig];
    CWAssertTrue(config.openNetwork.enabled);
    CWAssertEqualIntegers(config.openNetwork.tone, CWToneAmber);
    CWAssertTrue(config.openNetwork.treatWEPAsInsecure);
    CWAssertEqualObjects(config.openNetwork.messageID, config.messages[1].identifier);

    config.openNetwork.enabled = NO;
    config.openNetwork.tone = CWTonePurple;
    config.openNetwork.treatWEPAsInsecure = NO;
    NSError *error = nil;
    CWAssertTrue([store saveConfig:config error:&error]);

    CWConfig *loaded = [store loadConfig];
    CWAssertTrue(!loaded.openNetwork.enabled);
    CWAssertEqualIntegers(loaded.openNetwork.tone, CWTonePurple);
    CWAssertTrue(!loaded.openNetwork.treatWEPAsInsecure);
    CWAssertEqualObjects(loaded.openNetwork.messageID, loaded.messages[1].identifier);
}

static void testOpenNetworkRuleMessageFallsBackToFirstMessage(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @2,
                 @"messages": @[@{ @"id": @"m1", @"text": @"hi" }],
                 @"networks": @[],
                 @"openNetwork": @{ @"enabled": @YES, @"messageID": @"gone", @"tone": @"bogus" } },
              directory);
    CWConfig *config = [[[CWConfigStore alloc] initWithDirectoryURL:directory] loadConfig];
    CWAssertEqualObjects(config.openNetwork.messageID, @"m1");
    CWAssertEqualIntegers(config.openNetwork.tone, CWToneAmber);
}

void CWRunConfigStoreTests(void) {
    testMissingConfigReturnsDefaults();
    testMigratesVersion1Config();
    testMigrationWritesBackV2();
    testCleansMessagesAndNetworks();
    testEmptyMessagesGetDefault();
    testRoundTripV2AndPermissions();
    testUnknownModeIsSanitized();
    testCorruptJSONIsBackedUp();
    testWrongNetworksTypeIsCorrupt();
    testOpenNetworkRuleDefaultsAndRoundTrip();
    testOpenNetworkRuleMessageFallsBackToFirstMessage();
}
