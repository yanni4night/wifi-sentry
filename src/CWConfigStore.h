#import <Foundation/Foundation.h>
#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

extern NSString * const CWConfigStoreErrorDomain;

@interface CWConfig : NSObject
@property (nonatomic, copy) NSArray<CWMessage *> *messages;
@property (nonatomic, copy) NSArray<CWNetworkEntry *> *networks;
@property (nonatomic, strong) CWOpenNetworkRule *openNetwork;
@property (nonatomic) CWOverlayMode mode;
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
