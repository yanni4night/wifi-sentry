#import <Foundation/Foundation.h>
#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

extern NSString * const CWConfigStoreErrorDomain;

@interface CWConfig : NSObject
@property (nonatomic, copy) NSArray<NSString *> *networks;
@property (nonatomic) CWOverlayMode mode;
@property (nonatomic, copy) NSString *message;
+ (instancetype)defaultConfig;
@end

@interface CWConfigStore : NSObject
- (instancetype)initWithDirectoryURL:(NSURL *)directoryURL;
@property (nonatomic, readonly) NSURL *configFileURL;
@property (nonatomic, readonly, copy) NSString *lastLoadWarning; // @"" 表示无警告
- (CWConfig *)loadConfig;
- (BOOL)saveConfig:(CWConfig *)config error:(NSError * _Nullable * _Nullable)error;
@end

NS_ASSUME_NONNULL_END
