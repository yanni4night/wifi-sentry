#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWConfigStore.h"

static NSURL *makeTempDirectory(void) {
    NSString *name = [NSString stringWithFormat:@"corp-wifi-warn-%@", NSUUID.UUID.UUIDString];
    NSURL *url = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
    [[NSFileManager defaultManager] createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:NULL];
    return url;
}

static void testMissingConfigReturnsDefaults(void) {
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:makeTempDirectory()];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.networks.count, 0);
    CWAssertEqualIntegers(config.mode, CWOverlayModeBanner);
    CWAssertEqualObjects(config.message, CWDefaultWarningMessage);
    CWAssertEqualObjects(store.lastLoadWarning, @"");
}

static void testRoundTripAndPermissions(void) {
    NSURL *directory = makeTempDirectory();
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];

    CWConfig *config = [CWConfig defaultConfig];
    config.networks = @[@"Corp-WiFi", @"Home"];
    config.mode = CWOverlayModeBorder;
    config.message = @"自定义警示";

    NSError *error = nil;
    CWAssertTrue([store saveConfig:config error:&error]);

    CWConfig *loaded = [store loadConfig];
    CWAssertEqualObjects(loaded.networks, (@[@"Corp-WiFi", @"Home"]));
    CWAssertEqualIntegers(loaded.mode, CWOverlayModeBorder);
    CWAssertEqualObjects(loaded.message, @"自定义警示");

    NSDictionary *fileAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:store.configFileURL.path error:NULL];
    CWAssertEqualIntegers((NSInteger)[fileAttributes[NSFilePosixPermissions] unsignedLongValue], 0600);

    NSDictionary *directoryAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:directory.path error:NULL];
    CWAssertEqualIntegers((NSInteger)[directoryAttributes[NSFilePosixPermissions] unsignedLongValue], 0700);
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

static void testUnknownModeAndInvalidMessageAreSanitized(void) {
    NSURL *directory = makeTempDirectory();
    NSDictionary *json = @{ @"version": @1, @"networks": @[@"A"], @"mode": @"bogus", @"message": @"   " };
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:NULL];
    [data writeToURL:[directory URLByAppendingPathComponent:@"config.json"] atomically:YES];

    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualObjects(config.networks, (@[@"A"]));
    CWAssertEqualIntegers(config.mode, CWOverlayModeBanner);
    CWAssertEqualObjects(config.message, CWDefaultWarningMessage);
    CWAssertEqualObjects(store.lastLoadWarning, @""); // 可修复的字段不算文件损坏
}

static void testNetworksAreCleanedOnLoad(void) {
    NSURL *directory = makeTempDirectory();
    NSDictionary *json = @{ @"version": @1, @"networks": @[@"A", @"", @"A", @"B "] };
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:NULL];
    [data writeToURL:[directory URLByAppendingPathComponent:@"config.json"] atomically:YES];

    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    // 空串与精确重复被丢弃，顺序与首尾空格保留；纯空格 SSID 合法。
    CWAssertEqualObjects(config.networks, (@[@"A", @"B "]));
    CWAssertEqualObjects(store.lastLoadWarning, @"");

    NSDictionary *spacesJSON = @{ @"version": @1, @"networks": @[@"   ", @"   ", @"A"] };
    NSData *spacesData = [NSJSONSerialization dataWithJSONObject:spacesJSON options:0 error:NULL];
    [spacesData writeToURL:[directory URLByAppendingPathComponent:@"config.json"] atomically:YES];
    CWAssertEqualObjects([store loadConfig].networks, (@[@"   ", @"A"]));
}

void CWRunConfigStoreTests(void) {
    testMissingConfigReturnsDefaults();
    testRoundTripAndPermissions();
    testCorruptJSONIsBackedUp();
    testWrongNetworksTypeIsCorrupt();
    testUnknownModeAndInvalidMessageAreSanitized();
    testNetworksAreCleanedOnLoad();
}
