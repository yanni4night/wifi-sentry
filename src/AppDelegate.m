#import "AppDelegate.h"

#import "CWConfigStore.h"
#import "CWLoginItemManager.h"
#import "CWOverlayController.h"
#import "CWSettingsWindowController.h"
#import "CWStatusItemController.h"
#import "CWWiFiMonitor.h"
#import "CWWiFiProbe.h"

@interface AppDelegate () <CWWiFiMonitorDelegate, CWStatusItemControllerDelegate, CWSettingsWindowControllerDelegate>
@end

@implementation AppDelegate {
    CWConfigStore *_configStore;
    CWConfig *_config;
    CWLoginItemManager *_loginItemManager;
    CWStatusItemController *_statusItemController;
    CWSettingsWindowController *_settingsController;
    CWOverlayController *_overlay;
    CWWiFiMonitor *_monitor;
    CWWiFiState *_state;
    id<NSObject> _appNapActivity;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    // 常驻监测 + 悬停淡化依赖定时器；App Nap 会把它们合并成数秒一次，必须显式禁用。
    _appNapActivity = [[NSProcessInfo processInfo] beginActivityWithOptions:NSActivityUserInitiatedAllowingIdleSystemSleep
                                                                    reason:@"持续监测 Wi-Fi 并在需要时显示警告"];

    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSURL *supportDirectory = [[fileManager URLsForDirectory:NSApplicationSupportDirectory
                                                  inDomains:NSUserDomainMask] firstObject];
    NSURL *configDirectory = [supportDirectory URLByAppendingPathComponent:@"WiFiSentry" isDirectory:YES];

    _configStore = [[CWConfigStore alloc] initWithDirectoryURL:configDirectory];
    BOOL configFileExisted = [fileManager fileExistsAtPath:_configStore.configFileURL.path];
    _config = [_configStore loadConfig];
    NSString *loadWarning = _configStore.lastLoadWarning;

    // 先创建全部 UI 与回调对象，再启动监视器：start 会立即做一次检测并同步回调。
    _loginItemManager = [[CWLoginItemManager alloc] init];
    _statusItemController = [[CWStatusItemController alloc] initWithDelegate:self];
    _settingsController = [[CWSettingsWindowController alloc] initWithConfigStore:_configStore
                                                                   loginManager:_loginItemManager];
    _settingsController.delegate = self;

    // 覆盖层必须在监视器启动前就绪：start 会立即回调一次状态。
    _overlay = [[CWOverlayController alloc] init];

    _monitor = [[CWWiFiMonitor alloc] initWithProbe:[CWSystemWiFiProbe new]];
    _monitor.delegate = self;

    [self refreshLoginItemUI];

    [_monitor start];

    if (loadWarning.length > 0) {
        [self presentAlertWithMessage:@"配置文件损坏" informativeText:loadWarning];
    }

    if (!configFileExisted || _config.networks.count == 0) {
        [NSApp activateIgnoringOtherApps:YES];
        [_settingsController showWindow:nil];
    }
}

- (void)refreshUI {
    if (_state == nil) {
        return;
    }
    CWWarningSelection *selection = CWSelectWarning(_state,
                                                    _config.networks,
                                                    _config.messages,
                                                    _config.openNetwork);
    BOOL matched = selection != nil;
    BOOL configured = _config.networks.count > 0 || _config.openNetwork.enabled;
    [_statusItemController updateWithState:_state isMatched:matched isConfigured:configured];
    [_settingsController updateWithState:_state isMatched:matched];

    NSString *message = nil;
    CWTone tone = CWToneRed;
    if (selection != nil) {
        message = CWRenderWarningMessage(selection.messageTemplate, _state.ssid);
        tone = selection.tone;
    }
    [_overlay updateWithSSID:_state.ssid message:message tone:tone mode:_config.mode];
}

- (void)presentAlertWithMessage:(NSString *)message informativeText:(NSString *)informativeText {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = message;
    alert.informativeText = informativeText ?: @"";
    [alert runModal];
}

#pragma mark - Login item

- (void)refreshLoginItemUI {
    CWLoginItemStatus status = _loginItemManager.status;
    [_statusItemController updateLoginItemStatus:status];
    [_settingsController updateLoginItemStatus:status];
}

- (void)toggleLoginItem {
    // 每次点击都先读系统的真实状态，不用缓存的布尔值：
    // 用户可能刚在系统设置里批准了登录项。
    NSError *error = nil;
    switch (_loginItemManager.toggleAction) {
        case CWLoginItemToggleActionUnregister:
            if (![_loginItemManager setEnabled:NO error:&error]) {
                [self presentAlertWithMessage:@"无法关闭“登录时自动启动”"
                             informativeText:error.localizedDescription ?: @"未知错误"];
            }
            break;
        case CWLoginItemToggleActionShowGuidance:
            // 已登记、等待批准：不再重复 register/unregister，只给出指引。
            [self presentLoginItemApprovalAlert];
            break;
        case CWLoginItemToggleActionRegister:
            if (![_loginItemManager setEnabled:YES error:&error]) {
                [self presentAlertWithMessage:@"无法启用“登录时自动启动”"
                             informativeText:error.localizedDescription ?: @"未知错误"];
            } else if (_loginItemManager.status == CWLoginItemStatusRequiresApproval) {
                // 注册成功但系统要求用户批准；此时绝不能宣称登录项已启用。
                [self presentLoginItemApprovalAlert];
            }
            break;
    }
    // 无论成功失败，都按系统的真实状态回刷两处 UI。
    [self refreshLoginItemUI];
}

- (void)presentLoginItemApprovalAlert {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleInformational;
    alert.messageText = @"需要在系统设置中批准登录项";
    alert.informativeText = @"macOS 已登记“登录时自动启动”，但在你批准之前它不会生效。"
                            @"请前往“系统设置 > 通用 > 登录项”允许 WiFi 哨兵。";
    [alert addButtonWithTitle:@"打开系统设置"];
    [alert addButtonWithTitle:@"稍后"];
    if ([alert runModal] == NSAlertFirstButtonReturn) {
        NSURL *settingsURL = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.LoginItems-Settings.extension"];
        [[NSWorkspace sharedWorkspace] openURL:settingsURL];
    }
}

#pragma mark - CWWiFiMonitorDelegate

- (void)wifiMonitor:(CWWiFiMonitor *)monitor didUpdateState:(CWWiFiState *)state {
    _state = state;
    [self refreshUI];
}

#pragma mark - CWStatusItemControllerDelegate

- (void)statusItemOpenSettings:(CWStatusItemController *)controller {
    [_settingsController showWindow:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)statusItemToggleLoginItem:(CWStatusItemController *)controller {
    [self toggleLoginItem];
}

- (void)statusItemDidRequestLoginItemRefresh:(CWStatusItemController *)controller {
    // 菜单打开时重读系统状态，以便发现用户在系统设置里刚做的批准。
    [self refreshLoginItemUI];
}

- (void)statusItemQuit:(CWStatusItemController *)controller {
    [NSApp terminate:nil];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    [[NSProcessInfo processInfo] endActivity:_appNapActivity];
    _appNapActivity = nil;
}

#pragma mark - CWSettingsWindowControllerDelegate

- (void)settingsController:(CWSettingsWindowController *)controller didChangeConfig:(CWConfig *)config {
    _config = config;
    [self refreshUI];
}

- (void)settingsControllerDidRequestRetry:(CWSettingsWindowController *)controller {
    [_monitor checkNow];
}

- (void)settingsControllerDidRequestToggleLoginItem:(CWSettingsWindowController *)controller {
    [self toggleLoginItem];
}

@end
