#import "CWStatusItemController.h"

#import <AppKit/AppKit.h>

@implementation CWStatusItemController {
    id<CWStatusItemControllerDelegate> _delegate;
    NSStatusItem *_statusItem;
    NSMenuItem *_loginItemMenuItem;
    BOOL _loginItemEnabled;
}

- (instancetype)initWithDelegate:(id<CWStatusItemControllerDelegate>)delegate {
    if ((self = [super init])) {
        _delegate = delegate;
        _statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    }
    return self;
}

- (void)updateWithState:(CWWiFiState *)state isMatched:(BOOL)isMatched isConfigured:(BOOL)isConfigured {
    NSString *statusText = [self statusTextForState:state isMatched:isMatched];
    BOOL connectedButUnconfigured = state.kind == CWWiFiStateKindConnected && !isConfigured;

    NSMenu *menu = [[NSMenu alloc] init];

    NSMenuItem *statusLine = [[NSMenuItem alloc] initWithTitle:statusText action:nil keyEquivalent:@""];
    statusLine.enabled = NO;
    [menu addItem:statusLine];

    if (isMatched) {
        NSMenuItem *warningLine = [[NSMenuItem alloc] initWithTitle:@"正在显示网络安全警告" action:nil keyEquivalent:@""];
        warningLine.enabled = NO;
        [menu addItem:warningLine];
    }
    if (connectedButUnconfigured) {
        NSMenuItem *unconfiguredLine = [[NSMenuItem alloc] initWithTitle:@"未配置受监控网络" action:nil keyEquivalent:@""];
        unconfiguredLine.enabled = NO;
        [menu addItem:unconfiguredLine];
    }

    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *settingsItem = [[NSMenuItem alloc] initWithTitle:@"设置…"
                                                         action:@selector(statusItemOpenSettings:)
                                                  keyEquivalent:@","];
    settingsItem.target = self;
    [menu addItem:settingsItem];

    NSMenuItem *loginItem = [[NSMenuItem alloc] initWithTitle:@"登录时自动启动"
                                                      action:@selector(statusItemToggleLoginItem:)
                                               keyEquivalent:@""];
    loginItem.target = self;
    loginItem.state = _loginItemEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:loginItem];
    _loginItemMenuItem = loginItem;

    NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:@"退出 WiFi 警示"
                                                      action:@selector(statusItemQuit:)
                                               keyEquivalent:@"q"];
    quitItem.target = self;
    [menu addItem:quitItem];

    _statusItem.menu = menu;

    [self updateIconForState:state isMatched:isMatched];

    NSMutableArray<NSString *> *tooltipLines = [NSMutableArray arrayWithObject:statusText];
    if (isMatched) {
        [tooltipLines addObject:@"正在显示网络安全警告"];
    }
    if (connectedButUnconfigured) {
        [tooltipLines addObject:@"未配置受监控网络"];
    }
    _statusItem.button.toolTip = [tooltipLines componentsJoinedByString:@"\n"];
}

- (void)updateLoginItemEnabled:(BOOL)enabled {
    _loginItemEnabled = enabled;
    _loginItemMenuItem.state = enabled ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)statusItemOpenSettings:(id)sender {
    [_delegate statusItemOpenSettings:self];
}

- (void)statusItemToggleLoginItem:(id)sender {
    [_delegate statusItemToggleLoginItem:self];
}

- (void)statusItemQuit:(id)sender {
    [_delegate statusItemQuit:self];
}

- (NSString *)statusTextForState:(CWWiFiState *)state isMatched:(BOOL)isMatched {
    switch (state.kind) {
        case CWWiFiStateKindConnected:
            return isMatched
                ? [NSString stringWithFormat:@"当前命中：%@", state.ssid ?: @""]
                : [NSString stringWithFormat:@"当前网络：%@", state.ssid ?: @""];
        case CWWiFiStateKindNotConnected:
            return @"未连接 Wi-Fi";
        case CWWiFiStateKindWiFiOff:
            return @"Wi-Fi 已关闭";
        case CWWiFiStateKindUnavailable:
            return @"无法读取 Wi-Fi 名称（查看设置）";
    }
}

- (void)updateIconForState:(CWWiFiState *)state isMatched:(BOOL)isMatched {
    NSString *symbolName = @"wifi";
    NSColor *tintColor = nil;

    if (isMatched) {
        symbolName = @"exclamationmark.triangle.fill";
        tintColor = NSColor.systemRedColor;
    } else if (state.kind == CWWiFiStateKindUnavailable) {
        symbolName = @"exclamationmark.circle";
        tintColor = NSColor.systemOrangeColor;
    } else if (state.kind == CWWiFiStateKindWiFiOff) {
        symbolName = @"wifi.slash";
    }

    NSImage *image = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:@"WiFi 警示"];
    image.template = YES;
    _statusItem.button.image = image;
    _statusItem.button.contentTintColor = tintColor; // nil 恢复正常着色，避免警告色残留
}

@end
