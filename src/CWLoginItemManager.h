#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString * const CWLoginItemErrorDomain;

@interface CWLoginItemManager : NSObject
- (BOOL)isEnabled;
- (BOOL)requiresApproval;
- (BOOL)setEnabled:(BOOL)enabled error:(NSError * _Nullable * _Nullable)error;
@end

NS_ASSUME_NONNULL_END
