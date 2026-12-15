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
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSURL *supportDirectory = [[fileManager URLsForDirectory:NSApplicationSupportDirectory
                                                  inDomains:NSUserDomainMask] firstObject];
    NSURL *configDirectory = [supportDirectory URLByAppendingPathComponent:@"CorpWiFiWarn" isDirectory:YES];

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

    [_statusItemController updateLoginItemEnabled:_loginItemManager.isEnabled];
    [_settingsController updateLoginItemEnabled:_loginItemManager.isEnabled];

    [_monitor start];

    if (loadWarning.length > 0) {
        [self presentAlertWithMessage:@"配置文件损坏" informativeText:loadWarning];
    }

    if (!configFileExisted || _config.networks.count == 0) {
        [_settingsController showWindow:nil];
    }
}

- (void)refreshUI {
    if (_state == nil) {
        return;
    }
    BOOL matched = CWIsNetworkMatched(_state.ssid, _config.networks);
    [_statusItemController updateWithState:_state
                                 isMatched:matched
                              isConfigured:_config.networks.count > 0];
    [_settingsController updateWithState:_state isMatched:matched];
    [_overlay updateWithState:_state
                     networks:_config.networks
                         mode:_config.mode
                      message:_config.message];
}

- (void)presentAlertWithMessage:(NSString *)message informativeText:(NSString *)informativeText {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = message;
    alert.informativeText = informativeText ?: @"";
    [alert runModal];
}

#pragma mark - Login item

- (void)toggleLoginItem {
    BOOL target = !_loginItemManager.isEnabled;
    NSError *error = nil;
    if (![_loginItemManager setEnabled:target error:&error]) {
        NSString *message = target ? @"无法启用“登录时自动启动”" : @"无法关闭“登录时自动启动”";
        [self presentAlertWithMessage:message informativeText:error.localizedDescription ?: @"未知错误"];
    } else if (_loginItemManager.requiresApproval) {
        // 注册成功但系统要求用户批准；此时绝不能宣称登录项已启用。
        [self presentLoginItemApprovalAlert];
    }
    // 无论成功失败，都按系统的真实状态回刷两处 UI。
    BOOL actual = _loginItemManager.isEnabled;
    [_statusItemController updateLoginItemEnabled:actual];
    [_settingsController updateLoginItemEnabled:actual];
}

- (void)presentLoginItemApprovalAlert {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleInformational;
    alert.messageText = @"需要在系统设置中批准登录项";
    alert.informativeText = @"macOS 已登记“登录时自动启动”，但在你批准之前它不会生效。"
                            @"请前往“系统设置 > 通用 > 登录项”允许 WiFi 警示。";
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

- (void)statusItemQuit:(CWStatusItemController *)controller {
    [NSApp terminate:nil];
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
