#import "CWSettingsWindowController.h"

#import <AppKit/AppKit.h>

#import "CWLoginItemManager.h"
#import "CWMessageEditorView.h"
#import "CWToneStyle.h"

static const CGFloat CWSettingsWindowWidth = 560;
static const CGFloat CWSettingsWindowHeight = 720;
static const CGFloat CWSettingsHorizontalMargin = 20;
static const CGFloat CWNetworkListHeight = 170;
static const CGFloat CWNetworkListRowInset = 8;
static const CGFloat CWNetworkMessagePopupMinimumWidth = 160;
static const CGFloat CWNetworkTonePopupWidth = 110;
static const NSUInteger CWNetworkMessageSummaryLength = 40;

// 滚动视图的文档视图需要从顶部开始排布，NSView 默认坐标原点在左下角。
@interface CWFlippedView : NSView
@end

@implementation CWFlippedView
- (BOOL)isFlipped {
    return YES;
}
@end

@interface CWSettingsWindowController () <NSWindowDelegate>
@end

@implementation CWSettingsWindowController {
    CWConfigStore *_configStore;
    CWLoginItemManager *_loginManager;
    CWConfig *_config;
    CWWiFiState *_state;
    BOOL _isMatched;

    NSWindow *_window;
    BOOL _hasShownWindow;

    NSTextField *_statusLabel;
    NSButton *_retryButton;

    NSStackView *_networkListStack;
    NSTextField *_networkField;
    NSButton *_addCurrentNetworkButton;

    NSButton *_openNetworkCheckbox;
    NSPopUpButton *_openNetworkMessagePopup;
    NSPopUpButton *_openNetworkTonePopup;
    NSButton *_wepCheckbox;

    CWMessageEditorView *_messageEditorView;

    NSSegmentedControl *_modeControl;

    NSButton *_loginItemCheckbox;
    NSTextField *_loginItemHintLabel;
}

- (instancetype)initWithConfigStore:(CWConfigStore *)configStore
                       loginManager:(CWLoginItemManager *)loginManager {
    self = [super init];
    if (self) {
        _configStore = configStore;
        _loginManager = loginManager;
        _config = [configStore loadConfig];
        [self buildWindow];
        [self reloadControlsFromConfig];
        [self updateLoginItemStatus:loginManager.status];
    }
    return self;
}

#pragma mark - Window

- (void)showWindow:(nullable id)sender {
    if (!_hasShownWindow) {
        [_window center];
        _hasShownWindow = YES;
    }
    [_window makeKeyAndOrderFront:sender];
}

- (void)buildWindow {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, CWSettingsWindowWidth, CWSettingsWindowHeight)
                                                   styleMask:(NSWindowStyleMaskTitled
                                                              | NSWindowStyleMaskClosable
                                                              | NSWindowStyleMaskMiniaturizable)
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    window.title = @"WiFi 哨兵设置";
    window.releasedWhenClosed = NO;
    window.delegate = self;
    _window = window;

    NSView *contentView = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, CWSettingsWindowWidth, CWSettingsWindowHeight)];
    window.contentView = contentView;

    NSTabView *tabView = [[NSTabView alloc] initWithFrame:NSZeroRect];
    tabView.translatesAutoresizingMaskIntoConstraints = NO;
    [contentView addSubview:tabView];
    [NSLayoutConstraint activateConstraints:@[
        [tabView.leadingAnchor constraintEqualToAnchor:contentView.leadingAnchor constant:8],
        [tabView.trailingAnchor constraintEqualToAnchor:contentView.trailingAnchor constant:-8],
        [tabView.topAnchor constraintEqualToAnchor:contentView.topAnchor constant:8],
        [tabView.bottomAnchor constraintEqualToAnchor:contentView.bottomAnchor constant:-8],
    ]];

    [self addStatusSectionToStack:[self addTabWithTitle:@"状态" toTabView:tabView]];
    [self addMessagesSectionToStack:[self addTabWithTitle:@"文案" toTabView:tabView]];

    NSStackView *wifiStack = [self addTabWithTitle:@"Wi-Fi" toTabView:tabView];
    [self addNetworksSectionToStack:wifiStack];
    [self addOpenNetworkSectionToStack:wifiStack];

    NSStackView *displayStack = [self addTabWithTitle:@"显示与启动" toTabView:tabView];
    [self addDisplaySectionToStack:displayStack];
    [self addLoginItemSectionToStack:displayStack];
    [self addPrivacySectionToStack:displayStack];

    [self addAboutSectionToStack:[self addTabWithTitle:@"关于" toTabView:tabView]];
}

/// 为一个 tab 建立“可滚动的垂直堆栈”，返回供各区段追加内容的 stack。
- (NSStackView *)addTabWithTitle:(NSString *)title toTabView:(NSTabView *)tabView {
    NSTabViewItem *item = [[NSTabViewItem alloc] initWithIdentifier:title];
    item.label = title;

    NSScrollView *scrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scrollView.hasVerticalScroller = YES;
    scrollView.autohidesScrollers = YES;
    scrollView.borderType = NSNoBorder;

    NSStackView *stack = [NSStackView stackViewWithViews:@[]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 18;
    stack.edgeInsets = NSEdgeInsetsMake(CWSettingsHorizontalMargin,
                                       CWSettingsHorizontalMargin,
                                       CWSettingsHorizontalMargin,
                                       CWSettingsHorizontalMargin);
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    CWFlippedView *documentView = [[CWFlippedView alloc] initWithFrame:NSZeroRect];
    documentView.translatesAutoresizingMaskIntoConstraints = NO;
    [documentView addSubview:stack];
    scrollView.documentView = documentView;

    [NSLayoutConstraint activateConstraints:@[
        [documentView.leadingAnchor constraintEqualToAnchor:scrollView.contentView.leadingAnchor],
        [documentView.topAnchor constraintEqualToAnchor:scrollView.contentView.topAnchor],
        [documentView.widthAnchor constraintEqualToAnchor:scrollView.contentView.widthAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:documentView.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:documentView.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:documentView.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:documentView.bottomAnchor],
    ]];

    item.view = scrollView;
    [tabView addTabViewItem:item];
    return stack;
}

#pragma mark - View helpers

- (NSTextField *)sectionTitleLabel:(NSString *)title {
    NSTextField *label = [NSTextField labelWithString:title];
    label.font = [NSFont boldSystemFontOfSize:13];
    return label;
}

- (NSTextField *)wrappingLabel:(NSString *)text {
    NSTextField *label = [NSTextField wrappingLabelWithString:text];
    label.font = [NSFont systemFontOfSize:12];
    // 窗口不可调整大小；显式给出换行宽度（tab 内容区略窄），避免 AppKit 按单行计算高度。
    label.preferredMaxLayoutWidth = CWSettingsWindowWidth - 4 * CWSettingsHorizontalMargin - 20;
    return label;
}

- (NSTextField *)singleLineLabel:(NSString *)text {
    NSTextField *label = [NSTextField labelWithString:text];
    label.font = [NSFont systemFontOfSize:12];
    return label;
}

- (NSStackView *)sectionInStack:(NSStackView *)parent title:(NSString *)title {
    NSStackView *section = [NSStackView stackViewWithViews:@[]];
    section.orientation = NSUserInterfaceLayoutOrientationVertical;
    section.alignment = NSLayoutAttributeLeading;
    section.spacing = 8;
    section.translatesAutoresizingMaskIntoConstraints = NO;
    [section addArrangedSubview:[self sectionTitleLabel:title]];
    [parent addArrangedSubview:section];
    [section.widthAnchor constraintEqualToAnchor:parent.widthAnchor
                                       constant:-2 * CWSettingsHorizontalMargin].active = YES;
    return section;
}

- (NSScrollView *)scrollViewWithDocument:(NSView *)documentView {
    NSScrollView *scrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.hasVerticalScroller = YES;
    scrollView.autohidesScrollers = YES;
    scrollView.borderType = NSBezelBorder;

    CWFlippedView *flippedDocument = [[CWFlippedView alloc] initWithFrame:NSZeroRect];
    flippedDocument.translatesAutoresizingMaskIntoConstraints = NO;
    documentView.translatesAutoresizingMaskIntoConstraints = NO;
    [flippedDocument addSubview:documentView];
    scrollView.documentView = flippedDocument;

    [NSLayoutConstraint activateConstraints:@[
        [flippedDocument.leadingAnchor constraintEqualToAnchor:scrollView.contentView.leadingAnchor],
        [flippedDocument.topAnchor constraintEqualToAnchor:scrollView.contentView.topAnchor],
        [flippedDocument.widthAnchor constraintEqualToAnchor:scrollView.contentView.widthAnchor],
        [documentView.leadingAnchor constraintEqualToAnchor:flippedDocument.leadingAnchor],
        [documentView.trailingAnchor constraintEqualToAnchor:flippedDocument.trailingAnchor],
        [documentView.topAnchor constraintEqualToAnchor:flippedDocument.topAnchor],
        [documentView.bottomAnchor constraintEqualToAnchor:flippedDocument.bottomAnchor],
    ]];
    return scrollView;
}

#pragma mark - Sections

- (void)addStatusSectionToStack:(NSStackView *)root {
    NSStackView *section = [self sectionInStack:root title:@"当前状态"];

    _statusLabel = [self wrappingLabel:@""];
    _statusLabel.textColor = NSColor.labelColor;
    [section addArrangedSubview:_statusLabel];
    [_statusLabel.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;

    _retryButton = [NSButton buttonWithTitle:@"重试" target:self action:@selector(retryPressed:)];
    _retryButton.hidden = YES;
    [section addArrangedSubview:_retryButton];
}

- (void)addMessagesSectionToStack:(NSStackView *)root {
    NSStackView *section = [self sectionInStack:root title:@"文案"];

    _messageEditorView = [[CWMessageEditorView alloc] initWithMessages:_config.messages
                                                     inUseMessageIDs:[self inUseMessageIDs]];
    __weak typeof(self) weakSelf = self;
    _messageEditorView.onMessagesChanged = ^(NSArray<CWMessage *> *messages) {
        [weakSelf commitMessages:messages];
    };
    [section addArrangedSubview:_messageEditorView];
    [_messageEditorView.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;
}

- (void)addNetworksSectionToStack:(NSStackView *)root {
    NSStackView *section = [self sectionInStack:root title:@"受监控的 Wi-Fi"];

    NSTextField *hint = [self singleLineLabel:@"精确匹配，区分大小写。"];
    hint.textColor = NSColor.secondaryLabelColor;
    [section addArrangedSubview:hint];

    _networkListStack = [NSStackView stackViewWithViews:@[]];
    _networkListStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    _networkListStack.alignment = NSLayoutAttributeLeading;
    _networkListStack.spacing = 6;
    _networkListStack.edgeInsets = NSEdgeInsetsMake(6, CWNetworkListRowInset, 6, CWNetworkListRowInset);

    NSScrollView *listScrollView = [self scrollViewWithDocument:_networkListStack];
    [section addArrangedSubview:listScrollView];
    [listScrollView.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;
    [listScrollView.heightAnchor constraintEqualToConstant:CWNetworkListHeight].active = YES;

    NSStackView *inputRow = [NSStackView stackViewWithViews:@[]];
    inputRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    inputRow.alignment = NSLayoutAttributeCenterY;
    inputRow.spacing = 8;

    _networkField = [[NSTextField alloc] initWithFrame:NSZeroRect];
    _networkField.placeholderString = @"输入 Wi-Fi 名称";
    _networkField.target = self;
    _networkField.action = @selector(addNetworkFromField:);
    _networkField.cell.sendsActionOnEndEditing = NO;
    [_networkField setContentHuggingPriority:NSLayoutPriorityDefaultLow
                             forOrientation:NSLayoutConstraintOrientationHorizontal];
    [_networkField setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                            forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSButton *addButton = [NSButton buttonWithTitle:@"添加" target:self action:@selector(addNetworkFromField:)];
    [addButton setContentHuggingPriority:NSLayoutPriorityRequired
                         forOrientation:NSLayoutConstraintOrientationHorizontal];
    [inputRow addArrangedSubview:_networkField];
    [inputRow addArrangedSubview:addButton];
    [section addArrangedSubview:inputRow];
    [inputRow.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;

    _addCurrentNetworkButton = [NSButton buttonWithTitle:@"添加当前网络"
                                                  target:self
                                                  action:@selector(addCurrentNetwork:)];
    _addCurrentNetworkButton.enabled = NO;
    [section addArrangedSubview:_addCurrentNetworkButton];
}

- (void)addOpenNetworkSectionToStack:(NSStackView *)root {
    NSStackView *section = [self sectionInStack:root title:@"开放网络提醒"];

    _openNetworkCheckbox = [NSButton checkboxWithTitle:@"连接到开放（无密码）网络时提醒"
                                                target:self
                                                action:@selector(openNetworkEnabledChanged:)];
    [section addArrangedSubview:_openNetworkCheckbox];

    _openNetworkMessagePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _openNetworkMessagePopup.translatesAutoresizingMaskIntoConstraints = NO;
    _openNetworkMessagePopup.target = self;
    _openNetworkMessagePopup.action = @selector(openNetworkMessageChanged:);
    _openNetworkMessagePopup.font = [NSFont systemFontOfSize:12];
    [_openNetworkMessagePopup setContentHuggingPriority:NSLayoutPriorityDefaultLow
                                        forOrientation:NSLayoutConstraintOrientationHorizontal];
    [_openNetworkMessagePopup setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                                     forOrientation:NSLayoutConstraintOrientationHorizontal];
    [_openNetworkMessagePopup.widthAnchor constraintGreaterThanOrEqualToConstant:CWNetworkMessagePopupMinimumWidth].active = YES;

    _openNetworkTonePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _openNetworkTonePopup.translatesAutoresizingMaskIntoConstraints = NO;
    _openNetworkTonePopup.target = self;
    _openNetworkTonePopup.action = @selector(openNetworkToneChanged:);
    _openNetworkTonePopup.font = [NSFont systemFontOfSize:12];
    [_openNetworkTonePopup setContentHuggingPriority:NSLayoutPriorityRequired
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    [_openNetworkTonePopup setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                                  forOrientation:NSLayoutConstraintOrientationHorizontal];
    [_openNetworkTonePopup.widthAnchor constraintEqualToConstant:CWNetworkTonePopupWidth].active = YES;

    NSStackView *popupRow = [NSStackView stackViewWithViews:@[
        _openNetworkMessagePopup,
        _openNetworkTonePopup,
    ]];
    popupRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    popupRow.alignment = NSLayoutAttributeCenterY;
    popupRow.spacing = 8;
    [section addArrangedSubview:popupRow];
    [popupRow.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;

    _wepCheckbox = [NSButton checkboxWithTitle:@"把 WEP 网络也视为不安全"
                                       target:self
                                       action:@selector(wepInsecureChanged:)];
    [section addArrangedSubview:_wepCheckbox];
}

- (void)addDisplaySectionToStack:(NSStackView *)root {
    NSStackView *section = [self sectionInStack:root title:@"警告显示"];

    _modeControl = [NSSegmentedControl segmentedControlWithLabels:@[
        @"顶部警示条",
        @"悬浮警示卡片",
        @"屏幕描边 + 警示牌",
    ]
                                                    trackingMode:NSSegmentSwitchTrackingSelectOne
                                                          target:self
                                                          action:@selector(modeChanged:)];
    _modeControl.translatesAutoresizingMaskIntoConstraints = NO;
    [section addArrangedSubview:_modeControl];
    [_modeControl.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;
}

- (void)addLoginItemSectionToStack:(NSStackView *)root {
    NSStackView *section = [self sectionInStack:root title:@"启动"];

    _loginItemCheckbox = [NSButton checkboxWithTitle:@"登录时自动启动"
                                             target:self
                                             action:@selector(loginItemCheckboxPressed:)];
    _loginItemCheckbox.allowsMixedState = YES;
    [section addArrangedSubview:_loginItemCheckbox];

    _loginItemHintLabel = [self wrappingLabel:@"已登记，等待在“系统设置 > 通用 > 登录项”中批准。"];
    _loginItemHintLabel.textColor = NSColor.secondaryLabelColor;
    _loginItemHintLabel.hidden = YES;
    [section addArrangedSubview:_loginItemHintLabel];
    [_loginItemHintLabel.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;
}

- (void)addPrivacySectionToStack:(NSStackView *)root {
    NSTextField *privacyLabel = [self wrappingLabel:
        @"WiFi 哨兵只在本机读取当前 Wi-Fi 名称，不发起任何网络连接，不收集或上传数据。"];
    privacyLabel.textColor = NSColor.secondaryLabelColor;
    [root addArrangedSubview:privacyLabel];
    [privacyLabel.widthAnchor constraintEqualToAnchor:root.widthAnchor
                                            constant:-2 * CWSettingsHorizontalMargin].active = YES;
}

- (void)addAboutSectionToStack:(NSStackView *)root {
    NSStackView *section = [self sectionInStack:root title:@"关于"];

    NSImageView *iconView = [NSImageView imageViewWithImage:NSApp.applicationIconImage];
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    iconView.imageScaling = NSImageScaleProportionallyUpOrDown;
    [NSLayoutConstraint activateConstraints:@[
        [iconView.widthAnchor constraintEqualToConstant:64],
        [iconView.heightAnchor constraintEqualToConstant:64],
    ]];

    NSTextField *nameLabel = [NSTextField labelWithString:@"WiFi Sentry（WiFi 哨兵）"];
    nameLabel.font = [NSFont boldSystemFontOfSize:15];

    NSDictionary<NSString *, id> *info = NSBundle.mainBundle.infoDictionary;
    NSString *shortVersion = info[@"CFBundleShortVersionString"] ?: @"未知";
    NSString *buildVersion = info[@"CFBundleVersion"] ?: @"未知";
    NSTextField *versionLabel = [self singleLineLabel:
        [NSString stringWithFormat:@"版本 %@（构建 %@）", shortVersion, buildVersion]];
    versionLabel.textColor = NSColor.secondaryLabelColor;

    NSStackView *textStack = [NSStackView stackViewWithViews:@[nameLabel, versionLabel]];
    textStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    textStack.alignment = NSLayoutAttributeLeading;
    textStack.spacing = 4;

    NSStackView *header = [NSStackView stackViewWithViews:@[iconView, textStack]];
    header.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    header.alignment = NSLayoutAttributeCenterY;
    header.spacing = 12;
    [section addArrangedSubview:header];

    NSTextField *platformLabel = [self singleLineLabel:
        @"适用于 macOS 13 及以上 · 通用二进制（Intel 与 Apple Silicon）"];
    platformLabel.textColor = NSColor.secondaryLabelColor;
    [section addArrangedSubview:platformLabel];

    NSTextField *licenseLabel = [self singleLineLabel:@"MIT License · Copyright © 2026 yanni4night"];
    licenseLabel.textColor = NSColor.secondaryLabelColor;
    [section addArrangedSubview:licenseLabel];

    NSButton *revealButton = [NSButton buttonWithTitle:@"打开配置文件夹"
                                               target:self
                                               action:@selector(revealConfigFolder:)];
    [section addArrangedSubview:revealButton];
}

- (void)revealConfigFolder:(id)sender {
    NSURL *directory = [_configStore.configFileURL URLByDeletingLastPathComponent];
    [[NSWorkspace sharedWorkspace] openURL:directory];
}

#pragma mark - Config state

- (CWConfig *)configFromCurrentConfig {
    CWConfig *config = [CWConfig defaultConfig];
    config.networks = _config.networks;
    config.mode = _config.mode;
    config.messages = _config.messages;
    config.openNetwork = _config.openNetwork;
    return config;
}

- (CWConfig *)configWithNetworks:(NSArray<CWNetworkEntry *> *)networks
                            mode:(CWOverlayMode)mode
                        messages:(NSArray<CWMessage *> *)messages {
    CWConfig *config = [self configFromCurrentConfig];
    config.networks = networks;
    config.mode = mode;
    config.messages = messages;
    return config;
}

- (void)reloadControlsFromConfig {
    _modeControl.selectedSegment = _config.mode;
    [self updateMessageEditor];
    [self rebuildNetworkRows];
    [self updateOpenNetworkSection];
    [self updateStatusSection];
    [self updateAddCurrentNetworkButton];
}

- (BOOL)commitConfig:(CWConfig *)config {
    NSError *error = nil;
    if (![_configStore saveConfig:config error:&error]) {
        [self presentSaveError:error];
        [self rollbackToStoredConfig];
        return NO;
    }
    _config = config;
    [self reloadControlsFromConfig];
    [self.delegate settingsController:self didChangeConfig:_config];
    return YES;
}

- (void)rollbackToStoredConfig {
    _config = [_configStore loadConfig];
    [self reloadControlsFromConfig];
}

- (void)presentSaveError:(nullable NSError *)error {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = @"无法保存设置";
    alert.informativeText = error.localizedDescription ?: @"未知错误";
    [alert runModal];
}

- (void)commitNetworks:(NSArray<CWNetworkEntry *> *)networks {
    if ([networks isEqualToArray:_config.networks]) {
        return;
    }
    CWConfig *config = [self configWithNetworks:networks mode:_config.mode messages:_config.messages];
    [self commitConfig:config];
}

#pragma mark - Messages

- (NSSet<NSString *> *)inUseMessageIDs {
    NSMutableSet<NSString *> *identifiers = [NSMutableSet set];
    for (CWNetworkEntry *entry in _config.networks) {
        [identifiers addObject:entry.messageID];
    }
    if (_config.openNetwork.messageID != nil) {
        [identifiers addObject:_config.openNetwork.messageID];
    }
    return identifiers;
}

- (void)updateMessageEditor {
    [_messageEditorView updateMessages:_config.messages inUseMessageIDs:[self inUseMessageIDs]];
}

- (void)commitMessages:(NSArray<CWMessage *> *)messages {
    if ([messages isEqualToArray:_config.messages]) {
        return;
    }
    CWConfig *config = [self configWithNetworks:_config.networks mode:_config.mode messages:messages];
    // 保存成功后 reloadControlsFromConfig 会刷新文案区与网络行（网络行的文案下拉随之重建），
    // 并通知 delegate；保存失败则回滚到磁盘上的配置。
    [self commitConfig:config];
}

#pragma mark - Networks

- (void)rebuildNetworkRows {
    // 防御：条目指向不存在的文案时（例如配置被外部改过），回退到第一条文案并保存。
    NSArray<CWNetworkEntry *> *networks = [self networksWithResolvedMessageIDs];
    if (![networks isEqualToArray:_config.networks]) {
        // 保存成功会经 reloadControlsFromConfig 重新进入本方法；失败则回滚到磁盘上的配置。
        [self commitNetworks:networks];
        return;
    }

    for (NSView *view in [_networkListStack.arrangedSubviews copy]) {
        [_networkListStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }

    if (_config.networks.count == 0) {
        NSTextField *emptyLabel = [self singleLineLabel:@"尚未添加受监控网络"];
        emptyLabel.textColor = NSColor.secondaryLabelColor;
        [_networkListStack addArrangedSubview:emptyLabel];
        return;
    }

    NSUInteger index = 0;
    for (CWNetworkEntry *entry in _config.networks) {
        NSView *row = [self networkRowForEntry:entry index:index];
        [_networkListStack addArrangedSubview:row];
        [row.widthAnchor constraintEqualToAnchor:_networkListStack.widthAnchor
                                       constant:-2 * CWNetworkListRowInset].active = YES;
        index += 1;
    }
}

- (NSArray<CWNetworkEntry *> *)networksWithResolvedMessageIDs {
    NSMutableArray<CWNetworkEntry *> *networks = [NSMutableArray arrayWithCapacity:_config.networks.count];
    for (CWNetworkEntry *entry in _config.networks) {
        NSString *messageID = [self resolvedMessageIDForEntry:entry];
        if ([messageID isEqualToString:entry.messageID]) {
            [networks addObject:entry];
        } else {
            [networks addObject:[CWNetworkEntry entryWithSSID:entry.ssid
                                                    messageID:messageID
                                                         tone:entry.tone]];
        }
    }
    return networks;
}

- (NSString *)resolvedMessageIDForEntry:(CWNetworkEntry *)entry {
    if (CWMessageWithIdentifier(_config.messages, entry.messageID) != nil) {
        return entry.messageID;
    }
    return _config.messages.firstObject.identifier ?: @"";
}

- (NSView *)networkRowForEntry:(CWNetworkEntry *)entry index:(NSUInteger)index {
    NSTextField *ssidLabel = [NSTextField labelWithString:entry.ssid];
    ssidLabel.font = [NSFont systemFontOfSize:12];
    ssidLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    ssidLabel.toolTip = entry.ssid;
    [ssidLabel setContentHuggingPriority:NSLayoutPriorityDefaultLow
                         forOrientation:NSLayoutConstraintOrientationHorizontal];
    [ssidLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                       forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSButton *deleteButton = [NSButton buttonWithTitle:@"删除" target:self action:@selector(deleteNetwork:)];
    deleteButton.tag = (NSInteger)index;
    [deleteButton setContentHuggingPriority:NSLayoutPriorityRequired
                             forOrientation:NSLayoutConstraintOrientationHorizontal];
    [deleteButton setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                           forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSStackView *titleRow = [NSStackView stackViewWithViews:@[ssidLabel, deleteButton]];
    titleRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    titleRow.alignment = NSLayoutAttributeCenterY;
    titleRow.spacing = 8;

    NSStackView *controlsRow = [NSStackView stackViewWithViews:@[
        [self messagePopupForEntry:entry index:index],
        [self tonePopupForEntry:entry index:index],
    ]];
    controlsRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    controlsRow.alignment = NSLayoutAttributeCenterY;
    controlsRow.spacing = 8;

    NSStackView *row = [NSStackView stackViewWithViews:@[titleRow, controlsRow]];
    row.orientation = NSUserInterfaceLayoutOrientationVertical;
    row.alignment = NSLayoutAttributeWidth;
    row.spacing = 4;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    return row;
}

- (NSPopUpButton *)messagePopupForEntry:(CWNetworkEntry *)entry index:(NSUInteger)index {
    NSPopUpButton *popup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    popup.translatesAutoresizingMaskIntoConstraints = NO;
    popup.tag = (NSInteger)index;
    popup.target = self;
    popup.action = @selector(networkMessageChanged:);
    popup.font = [NSFont systemFontOfSize:12];
    [popup setContentHuggingPriority:NSLayoutPriorityDefaultLow
                     forOrientation:NSLayoutConstraintOrientationHorizontal];
    [popup setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    [popup.widthAnchor constraintGreaterThanOrEqualToConstant:CWNetworkMessagePopupMinimumWidth].active = YES;

    for (CWMessage *message in _config.messages) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:[self summaryForMessage:message]
                                                      action:nil
                                               keyEquivalent:@""];
        // 菜单项存文案 id：文案文本变化或列表重建后仍能按 id 找回当前选择。
        item.representedObject = message.identifier;
        item.toolTip = message.text;
        [popup.menu addItem:item];
    }

    NSString *messageID = [self resolvedMessageIDForEntry:entry];
    if (popup.numberOfItems > 0) {
        [popup selectItemAtIndex:0];
        for (NSMenuItem *item in popup.menu.itemArray) {
            if ([item.representedObject isEqual:messageID]) {
                [popup selectItem:item];
                break;
            }
        }
    }
    return popup;
}

- (NSPopUpButton *)tonePopupForEntry:(CWNetworkEntry *)entry index:(NSUInteger)index {
    NSPopUpButton *popup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    popup.translatesAutoresizingMaskIntoConstraints = NO;
    popup.tag = (NSInteger)index;
    popup.target = self;
    popup.action = @selector(networkToneChanged:);
    popup.font = [NSFont systemFontOfSize:12];
    [popup setContentHuggingPriority:NSLayoutPriorityRequired
                     forOrientation:NSLayoutConstraintOrientationHorizontal];
    [popup setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    [popup.widthAnchor constraintEqualToConstant:CWNetworkTonePopupWidth].active = YES;

    for (CWTone tone = CWToneRed; tone <= CWToneGraphite; tone++) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:[CWToneStyle localizedNameForTone:tone]
                                                      action:nil
                                               keyEquivalent:@""];
        item.image = [CWToneStyle swatchImageForTone:tone];
        item.tag = tone;
        [popup.menu addItem:item];
    }
    [popup selectItemWithTag:entry.tone];
    if (popup.selectedItem == nil) {
        [popup selectItemAtIndex:0];
    }
    return popup;
}

- (NSString *)summaryForMessage:(CWMessage *)message {
    NSString *summary = [message.text stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    if (summary.length <= CWNetworkMessageSummaryLength) {
        return summary;
    }
    return [[summary substringToIndex:CWNetworkMessageSummaryLength - 1] stringByAppendingString:@"…"];
}

- (void)networkMessageChanged:(NSPopUpButton *)sender {
    NSUInteger index = (NSUInteger)sender.tag;
    if (index >= _config.networks.count) {
        return;
    }
    NSString *messageID = sender.selectedItem.representedObject;
    if (![messageID isKindOfClass:[NSString class]]) {
        return;
    }
    CWNetworkEntry *entry = _config.networks[index];
    if ([entry.messageID isEqualToString:messageID]) {
        return;
    }
    [self replaceNetworkAtIndex:index
                      withEntry:[CWNetworkEntry entryWithSSID:entry.ssid
                                                   messageID:messageID
                                                        tone:entry.tone]];
}

- (void)networkToneChanged:(NSPopUpButton *)sender {
    NSUInteger index = (NSUInteger)sender.tag;
    if (index >= _config.networks.count || sender.selectedItem == nil) {
        return;
    }
    CWNetworkEntry *entry = _config.networks[index];
    CWTone tone = (CWTone)sender.selectedItem.tag;
    if (entry.tone == tone) {
        return;
    }
    [self replaceNetworkAtIndex:index
                      withEntry:[CWNetworkEntry entryWithSSID:entry.ssid
                                                   messageID:entry.messageID
                                                        tone:tone]];
}

- (void)replaceNetworkAtIndex:(NSUInteger)index withEntry:(CWNetworkEntry *)entry {
    NSMutableArray<CWNetworkEntry *> *networks = [_config.networks mutableCopy];
    networks[index] = entry;
    // commitNetworks 保存成功后刷新界面并通知 delegate；失败则弹错并回滚下拉选择。
    [self commitNetworks:networks];
}

- (void)addNetworkFromField:(id)sender {
    NSString *defaultMessageID = _config.messages.firstObject.identifier ?: @"";
    NSArray<CWNetworkEntry *> *networks = CWNetworkEntriesByAddingSSID(_config.networks,
                                                                       _networkField.stringValue,
                                                                       defaultMessageID);
    if (networks.count == _config.networks.count) {
        return;
    }
    if ([self commitConfig:[self configWithNetworks:networks mode:_config.mode messages:_config.messages]]) {
        _networkField.stringValue = @"";
    }
}

- (void)deleteNetwork:(NSButton *)sender {
    NSArray<CWNetworkEntry *> *networks = CWNetworkEntriesByRemovingIndex(_config.networks, (NSUInteger)sender.tag);
    [self commitNetworks:networks];
}

- (void)addCurrentNetwork:(id)sender {
    if (_state.kind != CWWiFiStateKindConnected || _state.ssid.length == 0) {
        return;
    }
    NSString *defaultMessageID = _config.messages.firstObject.identifier ?: @"";
    NSArray<CWNetworkEntry *> *networks = CWNetworkEntriesByAddingSSID(_config.networks,
                                                                       _state.ssid,
                                                                       defaultMessageID);
    [self commitNetworks:networks];
}

- (void)updateAddCurrentNetworkButton {
    _addCurrentNetworkButton.enabled = _state.kind == CWWiFiStateKindConnected && _state.ssid.length > 0;
}

#pragma mark - Open network rule

- (CWOpenNetworkRule *)openNetworkRuleWithEnabled:(BOOL)enabled
                                        messageID:(NSString *)messageID
                                             tone:(CWTone)tone
                               treatWEPAsInsecure:(BOOL)treatWEPAsInsecure {
    CWOpenNetworkRule *rule = [CWOpenNetworkRule defaultRuleWithMessageID:messageID];
    rule.enabled = enabled;
    rule.tone = tone;
    rule.treatWEPAsInsecure = treatWEPAsInsecure;
    return rule;
}

- (void)commitOpenNetworkRule:(CWOpenNetworkRule *)rule {
    CWConfig *config = [self configFromCurrentConfig];
    config.openNetwork = rule;
    [self commitConfig:config];
}

- (void)updateOpenNetworkSection {
    NSString *messageID = _config.openNetwork.messageID;
    if (_config.messages.count > 0 && CWMessageWithIdentifier(_config.messages, messageID) == nil) {
        // 防御：规则指向不存在的文案时（例如配置被外部改过），回退到第一条文案并保存。
        [self commitOpenNetworkRule:[self openNetworkRuleWithEnabled:_config.openNetwork.enabled
                                                           messageID:_config.messages.firstObject.identifier
                                                                tone:_config.openNetwork.tone
                                                  treatWEPAsInsecure:_config.openNetwork.treatWEPAsInsecure]];
        return;
    }

    _openNetworkCheckbox.state = _config.openNetwork.enabled ? NSControlStateValueOn : NSControlStateValueOff;
    _wepCheckbox.state = _config.openNetwork.treatWEPAsInsecure ? NSControlStateValueOn : NSControlStateValueOff;

    [_openNetworkMessagePopup removeAllItems];
    for (CWMessage *message in _config.messages) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:[self summaryForMessage:message]
                                                      action:nil
                                               keyEquivalent:@""];
        item.representedObject = message.identifier;
        item.toolTip = message.text;
        [_openNetworkMessagePopup.menu addItem:item];
    }
    if (_openNetworkMessagePopup.numberOfItems > 0) {
        [_openNetworkMessagePopup selectItemAtIndex:0];
        for (NSMenuItem *item in _openNetworkMessagePopup.menu.itemArray) {
            if ([item.representedObject isEqual:messageID]) {
                [_openNetworkMessagePopup selectItem:item];
                break;
            }
        }
    }

    [_openNetworkTonePopup removeAllItems];
    for (CWTone tone = CWToneRed; tone <= CWToneGraphite; tone++) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:[CWToneStyle localizedNameForTone:tone]
                                                      action:nil
                                               keyEquivalent:@""];
        item.image = [CWToneStyle swatchImageForTone:tone];
        item.tag = tone;
        [_openNetworkTonePopup.menu addItem:item];
    }
    [_openNetworkTonePopup selectItemWithTag:_config.openNetwork.tone];
    if (_openNetworkTonePopup.selectedItem == nil) {
        [_openNetworkTonePopup selectItemAtIndex:0];
    }
}

- (void)openNetworkEnabledChanged:(NSButton *)sender {
    BOOL enabled = sender.state == NSControlStateValueOn;
    if (enabled == _config.openNetwork.enabled) {
        return;
    }
    [self commitOpenNetworkRule:[self openNetworkRuleWithEnabled:enabled
                                                       messageID:_config.openNetwork.messageID
                                                            tone:_config.openNetwork.tone
                                              treatWEPAsInsecure:_config.openNetwork.treatWEPAsInsecure]];
}

- (void)openNetworkMessageChanged:(NSPopUpButton *)sender {
    NSString *messageID = sender.selectedItem.representedObject;
    if (![messageID isKindOfClass:[NSString class]]
        || [messageID isEqualToString:_config.openNetwork.messageID]) {
        return;
    }
    [self commitOpenNetworkRule:[self openNetworkRuleWithEnabled:_config.openNetwork.enabled
                                                       messageID:messageID
                                                            tone:_config.openNetwork.tone
                                              treatWEPAsInsecure:_config.openNetwork.treatWEPAsInsecure]];
}

- (void)openNetworkToneChanged:(NSPopUpButton *)sender {
    if (sender.selectedItem == nil) {
        return;
    }
    CWTone tone = (CWTone)sender.selectedItem.tag;
    if (tone == _config.openNetwork.tone) {
        return;
    }
    [self commitOpenNetworkRule:[self openNetworkRuleWithEnabled:_config.openNetwork.enabled
                                                       messageID:_config.openNetwork.messageID
                                                            tone:tone
                                              treatWEPAsInsecure:_config.openNetwork.treatWEPAsInsecure]];
}

- (void)wepInsecureChanged:(NSButton *)sender {
    BOOL treatWEPAsInsecure = sender.state == NSControlStateValueOn;
    if (treatWEPAsInsecure == _config.openNetwork.treatWEPAsInsecure) {
        return;
    }
    [self commitOpenNetworkRule:[self openNetworkRuleWithEnabled:_config.openNetwork.enabled
                                                       messageID:_config.openNetwork.messageID
                                                            tone:_config.openNetwork.tone
                                              treatWEPAsInsecure:treatWEPAsInsecure]];
}

#pragma mark - Display

- (void)modeChanged:(NSSegmentedControl *)sender {
    if (sender.selectedSegment < 0 || sender.selectedSegment > CWOverlayModeBorder) {
        return;
    }
    CWOverlayMode mode = (CWOverlayMode)sender.selectedSegment;
    if (mode == _config.mode) {
        return;
    }
    [self commitConfig:[self configWithNetworks:_config.networks mode:mode messages:_config.messages]];
}

#pragma mark - Status

- (void)updateWithState:(CWWiFiState *)state isMatched:(BOOL)isMatched {
    _state = state;
    _isMatched = isMatched;
    [self updateStatusSection];
    [self updateAddCurrentNetworkButton];
}

- (void)updateStatusSection {
    _statusLabel.stringValue = [self statusText];
    _retryButton.hidden = _state == nil || _state.kind != CWWiFiStateKindUnavailable;
}

- (NSString *)statusText {
    CWWiFiState *state = _state;
    if (state == nil) {
        return @"正在读取当前 Wi-Fi…";
    }

    switch (state.kind) {
        case CWWiFiStateKindConnected: {
            NSString *securityLine = [NSString stringWithFormat:@"当前网络安全：%@",
                                      CWWiFiSecurityDisplayName(state.security)];
            if (state.ssid.length == 0) {
                return [NSString stringWithFormat:
                    @"已连接 Wi-Fi，但无法获取网络名称（可能是隐藏网络）。\n%@", securityLine];
            }
            NSString *networkLine = [NSString stringWithFormat:@"当前网络：%@", state.ssid];
            NSString *resultLine;
            if (_isMatched) {
                resultLine = @"已命中监控规则，正在显示网络安全警告";
            } else if (_config.networks.count == 0 && !_config.openNetwork.enabled) {
                resultLine = @"未配置受监控网络";
            } else {
                resultLine = @"已监控，未命中受监控网络";
            }
            return [NSString stringWithFormat:@"%@\n%@\n%@", networkLine, securityLine, resultLine];
        }
        case CWWiFiStateKindNotConnected:
            return @"未连接 Wi-Fi。\n请连接 Wi-Fi 后再试。";
        case CWWiFiStateKindWiFiOff:
            return @"Wi-Fi 已关闭。\n请在系统设置中打开 Wi-Fi。";
        case CWWiFiStateKindUnavailable:
            return [NSString stringWithFormat:
                @"无法读取 Wi-Fi 名称。\n原因：%@\n请检查 Wi-Fi 是否开启，然后点击“重试”。",
                state.detail];
    }
}

#pragma mark - Login item

- (void)loginItemCheckboxPressed:(id)sender {
    // 只发出请求；系统状态与复选显示由 AppDelegate 切换后用 updateLoginItemStatus: 刷新。
    [self.delegate settingsControllerDidRequestToggleLoginItem:self];
}

- (void)updateLoginItemStatus:(CWLoginItemStatus)status {
    switch (status) {
        case CWLoginItemStatusEnabled:
            _loginItemCheckbox.state = NSControlStateValueOn;
            _loginItemHintLabel.hidden = YES;
            break;
        case CWLoginItemStatusRequiresApproval:
            // 混合态 + 提示：已登记但尚未生效，绝不显示为已启用。
            _loginItemCheckbox.state = NSControlStateValueMixed;
            _loginItemHintLabel.hidden = NO;
            break;
        case CWLoginItemStatusNotRegistered:
            _loginItemCheckbox.state = NSControlStateValueOff;
            _loginItemHintLabel.hidden = YES;
            break;
    }
}

- (void)windowDidBecomeKey:(NSNotification *)notification {
    // 用户可能刚在系统设置里批准了登录项；每次窗口获得焦点都重读真实状态。
    [self updateLoginItemStatus:_loginManager.status];
}

#pragma mark - Retry

- (void)retryPressed:(id)sender {
    [self.delegate settingsControllerDidRequestRetry:self];
}

@end
