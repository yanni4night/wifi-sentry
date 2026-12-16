#import "CWConfigStore.h"

NSString * const CWConfigStoreErrorDomain = @"CWConfigStoreErrorDomain";

typedef NS_ENUM(NSInteger, CWConfigStoreErrorCode) {
    CWConfigStoreErrorDirectoryUnavailable = 1,
    CWConfigStoreErrorDirectoryPermissions,
    CWConfigStoreErrorSerialization,
    CWConfigStoreErrorWrite,
    CWConfigStoreErrorFilePermissions,
};

static NSString *const CWConfigFileName = @"config.json";
static NSString *const CWCorruptBackupPrefix = @"config.json.corrupt-";
static NSString *const CWCorruptWarning = @"配置文件损坏，已备份并恢复默认设置。";
static const NSInteger CWConfigVersion = 2;

@implementation CWConfig

- (instancetype)init {
    self = [super init];
    if (self) {
        // 默认给开放网络一条独立文案：它的提醒措辞与普通受监控网络不同。
        CWMessage *generalMessage = [CWMessage messageWithIdentifier:NSUUID.UUID.UUIDString
                                                                text:CWDefaultMessageText];
        CWMessage *openNetworkMessage = [CWMessage messageWithIdentifier:NSUUID.UUID.UUIDString
                                                                    text:CWDefaultOpenNetworkMessageText];
        _messages = @[generalMessage, openNetworkMessage];
        _networks = @[];
        _openNetwork = [CWOpenNetworkRule defaultRuleWithMessageID:openNetworkMessage.identifier];
        _mode = CWOverlayModeBanner;
    }
    return self;
}

+ (instancetype)defaultConfig {
    return [[self alloc] init];
}

@end

@interface CWConfigStore ()
@property (nonatomic, readwrite, copy) NSURL *directoryURL;
@property (nonatomic, readwrite, copy) NSURL *configFileURL;
@property (nonatomic, readwrite, copy) NSString *lastLoadWarning;
@end

@implementation CWConfigStore

- (instancetype)initWithDirectoryURL:(NSURL *)directoryURL {
    self = [super init];
    if (self) {
        _directoryURL = [directoryURL copy];
        _configFileURL = [directoryURL URLByAppendingPathComponent:CWConfigFileName];
        _lastLoadWarning = @"";
    }
    return self;
}

#pragma mark - Loading

- (CWConfig *)loadConfig {
    self.lastLoadWarning = @"";

    NSFileManager *fileManager = [NSFileManager defaultManager];
    if (![fileManager fileExistsAtPath:self.configFileURL.path]) {
        return [CWConfig defaultConfig];
    }

    NSError *readError = nil;
    NSData *data = [NSData dataWithContentsOfURL:self.configFileURL options:0 error:&readError];
    if (data == nil) {
        [self handleCorruptFile];
        return [CWConfig defaultConfig];
    }

    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![root isKindOfClass:[NSDictionary class]]) {
        [self handleCorruptFile];
        return [CWConfig defaultConfig];
    }
    NSDictionary *dictionary = (NSDictionary *)root;

    id messagesValue = dictionary[@"messages"];
    if (messagesValue != nil && ![messagesValue isKindOfClass:[NSArray class]]) {
        [self handleCorruptFile];
        return [CWConfig defaultConfig];
    }

    id networksValue = dictionary[@"networks"];
    if (networksValue != nil && ![networksValue isKindOfClass:[NSArray class]]) {
        [self handleCorruptFile];
        return [CWConfig defaultConfig];
    }

    if ([self versionFromValue:dictionary[@"version"]] <= 1) {
        return [self migratedConfigFromDictionary:dictionary networks:networksValue];
    }
    return [self configFromV2Dictionary:dictionary messages:messagesValue networks:networksValue];
}

- (NSInteger)versionFromValue:(id)value {
    if ([value isKindOfClass:[NSNumber class]] || [value isKindOfClass:[NSString class]]) {
        return [value integerValue];
    }
    return 0;
}

- (CWOverlayMode)modeFromValue:(id)value {
    CWOverlayMode mode = CWOverlayModeBanner;
    if ([value isKindOfClass:[NSString class]] && CWOverlayModeFromString(value, &mode)) {
        return mode;
    }
    return CWOverlayModeBanner;
}

- (CWConfig *)migratedConfigFromDictionary:(NSDictionary *)dictionary networks:(id)networksValue {
    NSArray<NSString *> *ssids = nil;
    if (networksValue == nil) {
        ssids = @[];
    } else if ([self isStringArray:networksValue]) {
        ssids = networksValue;
    } else {
        [self handleCorruptFile];
        return [CWConfig defaultConfig];
    }

    CWConfig *config = [CWConfig defaultConfig];
    config.mode = [self modeFromValue:dictionary[@"mode"]];
    config.networks = [self networkEntriesFromSSIDs:ssids
                                         messageID:config.messages.firstObject.identifier];
    // 迁移结果立即尽力写回 v2；写失败不影响内存中的结果，也不提示文件损坏。
    [self saveConfig:config error:NULL];
    return config;
}

// 与 v1 的清理规则一致：丢弃空串和精确重复项，保留顺序与首尾空格。
- (NSArray<CWNetworkEntry *> *)networkEntriesFromSSIDs:(NSArray<NSString *> *)ssids
                                             messageID:(NSString *)messageID {
    NSMutableArray<CWNetworkEntry *> *entries = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSString *ssid in ssids) {
        if (ssid.length == 0 || [seen containsObject:ssid]) {
            continue;
        }
        [seen addObject:ssid];
        [entries addObject:[CWNetworkEntry entryWithSSID:ssid messageID:messageID tone:CWToneRed]];
    }
    return entries;
}

- (CWConfig *)configFromV2Dictionary:(NSDictionary *)dictionary messages:(id)messagesValue networks:(id)networksValue {
    CWConfig *config = [CWConfig defaultConfig];
    config.messages = [self cleanedMessages:messagesValue];
    config.networks = [self cleanedNetworkEntries:networksValue messages:config.messages];
    config.openNetwork = [self openNetworkRuleFromValue:dictionary[@"openNetwork"] messages:config.messages];
    config.mode = [self modeFromValue:dictionary[@"mode"]];
    return config;
}

static BOOL CWStrictBooleanFromValue(id value, BOOL fallback) {
    if ([value isKindOfClass:[NSNumber class]]
        && CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) {
        return [value boolValue];
    }
    return fallback;
}

- (CWOpenNetworkRule *)openNetworkRuleFromValue:(id)value messages:(NSArray<CWMessage *> *)messages {
    CWOpenNetworkRule *rule = [CWOpenNetworkRule defaultRuleWithMessageID:messages.firstObject.identifier ?: @""];
    if (![value isKindOfClass:[NSDictionary class]]) {
        return rule;
    }
    NSDictionary *dictionary = value;
    rule.enabled = CWStrictBooleanFromValue(dictionary[@"enabled"], rule.enabled);
    rule.treatWEPAsInsecure = CWStrictBooleanFromValue(dictionary[@"treatWEPAsInsecure"],
                                                       rule.treatWEPAsInsecure);

    id toneValue = dictionary[@"tone"];
    if ([toneValue isKindOfClass:[NSString class]]) {
        CWTone tone = rule.tone;
        if (CWToneFromString(toneValue, &tone)) {
            rule.tone = tone;
        }
    }

    id messageID = dictionary[@"messageID"];
    if ([messageID isKindOfClass:[NSString class]]
        && CWMessageWithIdentifier(messages, messageID) != nil) {
        rule.messageID = messageID;
    }
    return rule;
}

- (NSArray<CWMessage *> *)cleanedMessages:(id)value {
    NSMutableArray<CWMessage *> *messages = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    if ([value isKindOfClass:[NSArray class]]) {
        for (id element in (NSArray *)value) {
            if (![element isKindOfClass:[NSDictionary class]]) {
                continue;
            }
            NSDictionary *dictionary = element;
            id identifier = dictionary[@"id"];
            id text = dictionary[@"text"];
            if (![identifier isKindOfClass:[NSString class]] || ![text isKindOfClass:[NSString class]]) {
                continue;
            }
            if ([(NSString *)identifier length] == 0) {
                continue;
            }
            if (!CWIsValidMessageText(text)) {
                continue;
            }
            if ([seen containsObject:identifier]) {
                continue;
            }
            [seen addObject:identifier];
            [messages addObject:[CWMessage messageWithIdentifier:identifier text:text]];
        }
    }
    if (messages.count == 0) {
        [messages addObject:[CWMessage messageWithIdentifier:NSUUID.UUID.UUIDString
                                                        text:CWDefaultMessageText]];
    }
    return messages;
}

- (NSArray<CWNetworkEntry *> *)cleanedNetworkEntries:(id)value messages:(NSArray<CWMessage *> *)messages {
    NSMutableArray<CWNetworkEntry *> *entries = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    NSString *defaultMessageID = messages.firstObject.identifier;
    if ([value isKindOfClass:[NSArray class]]) {
        for (id element in (NSArray *)value) {
            if (![element isKindOfClass:[NSDictionary class]]) {
                continue;
            }
            NSDictionary *dictionary = element;
            id ssid = dictionary[@"ssid"];
            if (![ssid isKindOfClass:[NSString class]] || [(NSString *)ssid length] == 0) {
                continue;
            }
            if ([seen containsObject:ssid]) {
                continue;
            }
            [seen addObject:ssid];

            NSString *messageID = defaultMessageID;
            id messageIDValue = dictionary[@"messageID"];
            if ([messageIDValue isKindOfClass:[NSString class]]
                && CWMessageWithIdentifier(messages, messageIDValue) != nil) {
                messageID = messageIDValue;
            }

            CWTone tone = CWToneRed;
            id toneValue = dictionary[@"tone"];
            if ([toneValue isKindOfClass:[NSString class]]) {
                CWTone parsedTone = CWToneRed;
                if (CWToneFromString(toneValue, &parsedTone)) {
                    tone = parsedTone;
                }
            }

            [entries addObject:[CWNetworkEntry entryWithSSID:ssid messageID:messageID tone:tone]];
        }
    }
    return entries;
}

- (BOOL)isStringArray:(id)value {
    if (![value isKindOfClass:[NSArray class]]) {
        return NO;
    }
    for (id element in (NSArray *)value) {
        if (![element isKindOfClass:[NSString class]]) {
            return NO;
        }
    }
    return YES;
}

- (void)handleCorruptFile {
    NSError *backupError = nil;
    NSURL *backupURL = [self backupCorruptFileWithError:&backupError];
    if (backupURL != nil) {
        self.lastLoadWarning = CWCorruptWarning;
    } else {
        // 备份失败时保留原文件，避免丢失用户数据。
        self.lastLoadWarning = [NSString stringWithFormat:@"配置文件损坏，备份失败，已恢复默认设置：%@",
                                backupError.localizedDescription ?: @"未知错误"];
    }
}

- (nullable NSURL *)backupCorruptFileWithError:(NSError * _Nullable * _Nullable)error {
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    formatter.dateFormat = @"yyyyMMdd-HHmmss";
    NSString *stamp = [formatter stringFromDate:[NSDate date]];

    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *baseName = [NSString stringWithFormat:@"%@%@", CWCorruptBackupPrefix, stamp];
    NSString *candidate = baseName;
    NSUInteger suffix = 2;
    while ([fileManager fileExistsAtPath:[self.directoryURL URLByAppendingPathComponent:candidate].path]) {
        candidate = [NSString stringWithFormat:@"%@-%lu", baseName, (unsigned long)suffix];
        suffix += 1;
    }

    NSURL *backupURL = [self.directoryURL URLByAppendingPathComponent:candidate];
    if (![fileManager moveItemAtURL:self.configFileURL toURL:backupURL error:error]) {
        return nil;
    }
    return backupURL;
}

#pragma mark - Saving

- (BOOL)saveConfig:(CWConfig *)config error:(NSError * _Nullable * _Nullable)error {
    NSError *directoryError = nil;
    if (![self prepareDirectoryWithError:&directoryError]) {
        if (error != NULL) {
            *error = directoryError;
        }
        return NO;
    }

    NSMutableArray<NSDictionary *> *messages = [NSMutableArray array];
    for (CWMessage *message in config.messages) {
        [messages addObject:@{ @"id": message.identifier, @"text": message.text }];
    }

    NSMutableArray<NSDictionary *> *networks = [NSMutableArray array];
    for (CWNetworkEntry *entry in config.networks) {
        [networks addObject:@{
            @"ssid": entry.ssid,
            @"messageID": entry.messageID,
            @"tone": CWToneToString(entry.tone),
        }];
    }

    NSString *openMessageID = config.openNetwork.messageID
        ?: config.messages.firstObject.identifier
        ?: @"";

    NSDictionary *json = @{
        @"version": @(CWConfigVersion),
        @"mode": CWOverlayModeToString(config.mode),
        @"messages": messages,
        @"networks": networks,
        @"openNetwork": @{
            @"enabled": @(config.openNetwork.enabled),
            @"messageID": openMessageID,
            @"tone": CWToneToString(config.openNetwork.tone),
            @"treatWEPAsInsecure": @(config.openNetwork.treatWEPAsInsecure),
        },
    };

    NSError *serializationError = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:&serializationError];
    if (data == nil) {
        if (error != NULL) {
            *error = [self errorWithCode:CWConfigStoreErrorSerialization
                             description:@"无法序列化配置"
                              underlying:serializationError];
        }
        return NO;
    }

    NSError *writeError = nil;
    if (![data writeToURL:self.configFileURL options:NSDataWritingAtomic error:&writeError]) {
        if (error != NULL) {
            *error = [self errorWithCode:CWConfigStoreErrorWrite
                             description:@"无法写入配置文件"
                              underlying:writeError];
        }
        return NO;
    }

    NSError *permissionError = nil;
    BOOL permissionsSet = [[NSFileManager defaultManager]
        setAttributes:@{NSFilePosixPermissions: @(0600)}
         ofItemAtPath:self.configFileURL.path
                error:&permissionError];
    if (!permissionsSet) {
        if (error != NULL) {
            *error = [self errorWithCode:CWConfigStoreErrorFilePermissions
                             description:@"无法设置配置文件权限"
                              underlying:permissionError];
        }
        return NO;
    }

    return YES;
}

- (BOOL)prepareDirectoryWithError:(NSError * _Nullable * _Nullable)error {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSError *createError = nil;
    BOOL created = [fileManager createDirectoryAtURL:self.directoryURL
                         withIntermediateDirectories:YES
                                          attributes:nil
                                               error:&createError];
    if (!created) {
        if (error != NULL) {
            *error = [self errorWithCode:CWConfigStoreErrorDirectoryUnavailable
                             description:@"无法创建配置目录"
                              underlying:createError];
        }
        return NO;
    }

    NSError *permissionError = nil;
    BOOL permissionsSet = [fileManager setAttributes:@{NSFilePosixPermissions: @(0700)}
                                        ofItemAtPath:self.directoryURL.path
                                               error:&permissionError];
    if (!permissionsSet) {
        if (error != NULL) {
            *error = [self errorWithCode:CWConfigStoreErrorDirectoryPermissions
                             description:@"无法设置配置目录权限"
                              underlying:permissionError];
        }
        return NO;
    }

    return YES;
}

- (NSError *)errorWithCode:(CWConfigStoreErrorCode)code
               description:(NSString *)description
                underlying:(NSError * _Nullable)underlying {
    NSMutableDictionary *userInfo = [NSMutableDictionary dictionary];
    userInfo[NSLocalizedDescriptionKey] = description;
    if (underlying != nil) {
        userInfo[NSUnderlyingErrorKey] = underlying;
    }
    return [NSError errorWithDomain:CWConfigStoreErrorDomain code:code userInfo:userInfo];
}

@end
