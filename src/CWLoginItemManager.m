#import "CWLoginItemManager.h"

#import <ServiceManagement/ServiceManagement.h>

NSString * const CWLoginItemErrorDomain = @"CWLoginItemErrorDomain";

typedef NS_ENUM(NSInteger, CWLoginItemErrorCode) {
    CWLoginItemErrorUnsupportedSystem = 1,
};

@implementation CWLoginItemManager

- (BOOL)isEnabled {
    if (@available(macOS 13.0, *)) {
        return SMAppService.mainAppService.status == SMAppServiceStatusEnabled;
    }
    return NO;
}

- (BOOL)requiresApproval {
    if (@available(macOS 13.0, *)) {
        return SMAppService.mainAppService.status == SMAppServiceStatusRequiresApproval;
    }
    return NO;
}

- (BOOL)setEnabled:(BOOL)enabled error:(NSError * _Nullable * _Nullable)error {
    if (@available(macOS 13.0, *)) {
        SMAppService *service = SMAppService.mainAppService;
        SMAppServiceStatus status = service.status;
        // 状态已是目标值时直接成功，避免重复 register/unregister 报错。
        // 注意 RequiresApproval 表示“已注册、等待用户批准”，关闭时仍需 unregister。
        if (enabled && status == SMAppServiceStatusEnabled) {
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
