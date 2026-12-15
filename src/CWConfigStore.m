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

@implementation CWConfig

- (instancetype)init {
    self = [super init];
    if (self) {
        _networks = @[];
        _mode = CWOverlayModeBanner;
        _message = CWDefaultWarningMessage;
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

    id networksValue = dictionary[@"networks"];
    if (networksValue != nil && ![self isStringArray:networksValue]) {
        [self handleCorruptFile];
        return [CWConfig defaultConfig];
    }

    CWConfig *config = [CWConfig defaultConfig];
    if ([networksValue isKindOfClass:[NSArray class]]) {
        config.networks = [self cleanedNetworks:networksValue];
    }

    id modeValue = dictionary[@"mode"];
    if ([modeValue isKindOfClass:[NSString class]]) {
        CWOverlayMode mode = CWOverlayModeBanner;
        if (CWOverlayModeFromString(modeValue, &mode)) {
            config.mode = mode;
        }
    }

    id messageValue = dictionary[@"message"];
    if ([messageValue isKindOfClass:[NSString class]] && CWIsValidMessage(messageValue)) {
        config.message = messageValue;
    }

    return config;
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

// 手工编辑过的名单可能含空串或精确重复项：按原顺序清理。
// 只比较原始字符串，因此“仅由空格组成”的合法 SSID 和首尾空格都会保留。
- (NSArray<NSString *> *)cleanedNetworks:(NSArray<NSString *> *)networks {
    NSMutableArray<NSString *> *cleaned = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSString *network in networks) {
        if (network.length == 0 || [seen containsObject:network]) {
            continue;
        }
        [seen addObject:network];
        [cleaned addObject:network];
    }
    return cleaned;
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

    NSDictionary *json = @{
        @"version": @1,
        @"networks": config.networks,
        @"mode": CWOverlayModeToString(config.mode),
        @"message": config.message,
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
