#import <Foundation/Foundation.h>
#import <ServiceManagement/ServiceManagement.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString * const CWLoginItemErrorDomain;

typedef NS_ENUM(NSInteger, CWLoginItemStatus) {
    CWLoginItemStatusNotRegistered = 0,
    CWLoginItemStatusEnabled,
    CWLoginItemStatusRequiresApproval,
};

typedef NS_ENUM(NSInteger, CWLoginItemToggleAction) {
    CWLoginItemToggleActionRegister = 0,
    CWLoginItemToggleActionUnregister,
    CWLoginItemToggleActionShowGuidance,
};

/// 把 SMAppService 的原始状态归一为应用关心的三种状态（未知状态一律视为未注册）。
CWLoginItemStatus CWLoginItemStatusFromSMAppServiceStatus(SMAppServiceStatus status);
/// 根据当前状态决定点击开关时应该执行的动作。
CWLoginItemToggleAction CWLoginItemToggleActionForStatus(SMAppServiceStatus status);

@interface CWLoginItemManager : NSObject
@property (nonatomic, readonly) CWLoginItemStatus status;
@property (nonatomic, readonly) CWLoginItemToggleAction toggleAction;
- (BOOL)setEnabled:(BOOL)enabled error:(NSError * _Nullable * _Nullable)error;
@end

NS_ASSUME_NONNULL_END
