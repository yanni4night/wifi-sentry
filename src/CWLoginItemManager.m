#import "CWLoginItemManager.h"

NSString * const CWLoginItemErrorDomain = @"CWLoginItemErrorDomain";

typedef NS_ENUM(NSInteger, CWLoginItemErrorCode) {
    CWLoginItemErrorUnsupportedSystem = 1,
};

CWLoginItemStatus CWLoginItemStatusFromSMAppServiceStatus(SMAppServiceStatus status) {
    switch (status) {
        case SMAppServiceStatusEnabled:
            return CWLoginItemStatusEnabled;
        case SMAppServiceStatusRequiresApproval:
            return CWLoginItemStatusRequiresApproval;
        case SMAppServiceStatusNotRegistered:
        case SMAppServiceStatusNotFound:
        default:
            return CWLoginItemStatusNotRegistered;
    }
}

CWLoginItemToggleAction CWLoginItemToggleActionForStatus(SMAppServiceStatus status) {
    switch (status) {
        case SMAppServiceStatusEnabled:
            return CWLoginItemToggleActionUnregister;
        case SMAppServiceStatusRequiresApproval:
            return CWLoginItemToggleActionShowGuidance;
        case SMAppServiceStatusNotRegistered:
        case SMAppServiceStatusNotFound:
        default:
            return CWLoginItemToggleActionRegister;
    }
}

@implementation CWLoginItemManager

- (CWLoginItemStatus)status {
    if (@available(macOS 13.0, *)) {
        return CWLoginItemStatusFromSMAppServiceStatus(SMAppService.mainAppService.status);
    }
    return CWLoginItemStatusNotRegistered;
}

- (CWLoginItemToggleAction)toggleAction {
    if (@available(macOS 13.0, *)) {
        return CWLoginItemToggleActionForStatus(SMAppService.mainAppService.status);
    }
    return CWLoginItemToggleActionRegister;
}

- (BOOL)setEnabled:(BOOL)enabled error:(NSError * _Nullable * _Nullable)error {
    if (@available(macOS 13.0, *)) {
        SMAppService *service = SMAppService.mainAppService;
        SMAppServiceStatus status = service.status;
        // 状态已是目标值时直接成功，避免重复 register/unregister 报错。
        // RequiresApproval 表示“已注册、等待用户批准”：注册请求视为已完成，
        // 但调用方必须按 status 显示，绝不能据此宣称已启用。
        if (enabled && (status == SMAppServiceStatusEnabled || status == SMAppServiceStatusRequiresApproval)) {
            return YES;
        }
        if (!enabled && (status == SMAppServiceStatusNotRegistered || status == SMAppServiceStatusNotFound)) {
            return YES;
        }

        NSError *operationError = nil;
        BOOL success = enabled
            ? [service registerAndReturnError:&operationError]
            : [service unregisterAndReturnError:&operationError];
        if (!success) {
            if (error != NULL) {
                *error = operationError;
            }
            return NO;
        }
        return YES;
    }

    if (error != NULL) {
        *error = [NSError errorWithDomain:CWLoginItemErrorDomain
                                     code:CWLoginItemErrorUnsupportedSystem
                                 userInfo:@{
                                     NSLocalizedDescriptionKey:
                                         @"当前系统版本不支持登录项管理（需要 macOS 13 或更高版本）。"
                                 }];
    }
    return NO;
}

@end
