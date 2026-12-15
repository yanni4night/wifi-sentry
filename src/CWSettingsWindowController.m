#import "CWSettingsWindowController.h"

#import <AppKit/AppKit.h>

#import "CWLoginItemManager.h"

static const CGFloat CWSettingsWindowWidth = 560;
static const CGFloat CWSettingsWindowHeight = 720;
static const CGFloat CWSettingsHorizontalMargin = 20;
static const CGFloat CWNetworkListHeight = 110;
static const CGFloat CWMessageEditorHeight = 80;
static const CGFloat CWNetworkListRowInset = 8;

// 滚动视图的文档视图需要从顶部开始排布，NSView 默认坐标原点在左下角。
@interface CWFlippedView : NSView
@end

@implementation CWFlippedView
- (BOOL)isFlipped {
    return YES;
}
@end

@interface CWSettingsWindowController () <NSWindowDelegate, NSTextViewDelegate>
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

    NSSegmentedControl *_modeControl;
    NSTextView *_messageTextView;
    NSTextField *_messageCountLabel;
    NSTextField *_messageErrorLabel;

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

    NSScrollView *scrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.hasVerticalScroller = YES;
    scrollView.autohidesScrollers = YES;
    scrollView.borderType = NSNoBorder;
    [contentView addSubview:scrollView];
    [NSLayoutConstraint activateConstraints:@[
        [scrollView.leadingAnchor constraintEqualToAnchor:contentView.leadingAnchor],
        [scrollView.trailingAnchor constraintEqualToAnchor:contentView.trailingAnchor],
        [scrollView.topAnchor constraintEqualToAnchor:contentView.topAnchor],
        [scrollView.bottomAnchor constraintEqualToAnchor:contentView.bottomAnchor],
    ]];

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

    [self addStatusSectionToStack:stack];
    [self addNetworksSectionToStack:stack];
    [self addDisplaySectionToStack:stack];
    [self addLoginItemSectionToStack:stack];
    [self addPrivacySectionToStack:stack];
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
    // 窗口不可调整大小；显式给出换行宽度，避免 AppKit 按单行计算高度。
    label.preferredMaxLayoutWidth = CWSettingsWindowWidth - 4 * CWSettingsHorizontalMargin;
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

    NSTextField *messageTitle = [self singleLineLabel:@"警示语"];
    [section addArrangedSubview:messageTitle];

    _messageTextView = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 300, CWMessageEditorHeight)];
    _messageTextView.font = [NSFont systemFontOfSize:13];
    _messageTextView.delegate = self;
    _messageTextView.richText = NO;
    _messageTextView.allowsUndo = YES;
    _messageTextView.autoresizingMask = NSViewWidthSizable;
    _messageTextView.minSize = NSMakeSize(0, CWMessageEditorHeight);
    _messageTextView.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    _messageTextView.verticallyResizable = YES;
    _messageTextView.horizontallyResizable = NO;
    _messageTextView.textContainer.widthTracksTextView = YES;
    _messageTextView.textContainer.containerSize = NSMakeSize(0, CGFLOAT_MAX);

    NSScrollView *messageScrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    messageScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    messageScrollView.hasVerticalScroller = YES;
    messageScrollView.autohidesScrollers = YES;
    messageScrollView.borderType = NSBezelBorder;
    messageScrollView.documentView = _messageTextView;
    [section addArrangedSubview:messageScrollView];
    [messageScrollView.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;
    [messageScrollView.heightAnchor constraintEqualToConstant:CWMessageEditorHeight].active = YES;

    _messageCountLabel = [self singleLineLabel:@""];
    _messageCountLabel.textColor = NSColor.secondaryLabelColor;
    [section addArrangedSubview:_messageCountLabel];

    _messageErrorLabel = [self singleLineLabel:@"警示语不能为空"];
    _messageErrorLabel.textColor = NSColor.systemRedColor;
    _messageErrorLabel.hidden = YES;
    [section addArrangedSubview:_messageErrorLabel];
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

#pragma mark - Config state

- (CWConfig *)configWithNetworks:(NSArray<CWNetworkEntry *> *)networks
                            mode:(CWOverlayMode)mode
                        messages:(NSArray<CWMessage *> *)messages {
    CWConfig *config = [CWConfig defaultConfig];
    config.networks = networks;
    config.mode = mode;
    config.messages = messages;
    return config;
}

- (void)reloadControlsFromConfig {
    _modeControl.selectedSegment = _config.mode;
    NSString *messageText = _config.messages.firstObject.text ?: @"";
    if (![_messageTextView.string isEqualToString:messageText]) {
        _messageTextView.string = messageText;
        _messageTextView.font = [NSFont systemFontOfSize:13];
    }
    _messageErrorLabel.hidden = YES;
    [self updateMessageCount];
    [self rebuildNetworkList];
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

#pragma mark - Networks

- (void)rebuildNetworkList {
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
        NSTextField *label = [NSTextField labelWithString:entry.ssid];
        label.font = [NSFont systemFontOfSize:12];
        label.lineBreakMode = NSLineBreakByTruncatingMiddle;
        label.toolTip = entry.ssid;
        [label setContentHuggingPriority:NSLayoutPriorityDefaultLow
                         forOrientation:NSLayoutConstraintOrientationHorizontal];

        NSButton *deleteButton = [NSButton buttonWithTitle:@"删除" target:self action:@selector(deleteNetwork:)];
        deleteButton.tag = (NSInteger)index;
        [deleteButton setContentHuggingPriority:NSLayoutPriorityRequired
                                forOrientation:NSLayoutConstraintOrientationHorizontal];
        [deleteButton setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                              forOrientation:NSLayoutConstraintOrientationHorizontal];

        NSStackView *row = [NSStackView stackViewWithViews:@[label, deleteButton]];
        row.orientation = NSUserInterfaceLayoutOrientationHorizontal;
        row.alignment = NSLayoutAttributeCenterY;
        row.spacing = 8;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [_networkListStack addArrangedSubview:row];
        [row.widthAnchor constraintEqualToAnchor:_networkListStack.widthAnchor
                                       constant:-2 * CWNetworkListRowInset].active = YES;
        index += 1;
    }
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

- (NSArray<CWMessage *> *)messagesByReplacingFirstText:(NSString *)text {
    CWMessage *first = _config.messages.firstObject;
    if (first == nil) {
        return @[[CWMessage messageWithIdentifier:NSUUID.UUID.UUIDString text:text]];
    }
    NSMutableArray<CWMessage *> *messages = [_config.messages mutableCopy];
    messages[0] = [CWMessage messageWithIdentifier:first.identifier text:text];
    return messages;
}

- (void)updateMessageCount {
    [self updateMessageCountForLength:_messageTextView.string.length];
}

- (void)updateMessageCountForLength:(NSUInteger)length {
    _messageCountLabel.stringValue = [NSString stringWithFormat:@"%lu / %lu",
                                      (unsigned long)length,
                                      (unsigned long)CWMaxMessageTextLength];
}

- (BOOL)textView:(NSTextView *)textView
    shouldChangeTextInRange:(NSRange)affectedCharRange
    replacementString:(NSString *)replacementString {
    if (textView != _messageTextView) {
        return YES;
    }
    NSUInteger newLength = textView.string.length - affectedCharRange.length + replacementString.length;
    if (newLength <= CWMaxMessageTextLength) {
        return YES;
    }
    // 超限时拒绝整段输入（而不是静默截断），并复用提示区域说明原因。
    NSBeep();
    _messageErrorLabel.stringValue = [NSString stringWithFormat:@"最多 %lu 字",
                                      (unsigned long)CWMaxMessageTextLength];
    _messageErrorLabel.hidden = NO;
    return NO;
}

- (void)textDidChange:(NSNotification *)notification {
    if (notification.object != _messageTextView) {
        return;
    }

    NSString *text = _messageTextView.string;
    [self updateMessageCountForLength:text.length];

    if (!CWIsValidMessageText(text)) {
        _messageErrorLabel.stringValue = @"警示语不能为空";
        _messageErrorLabel.hidden = NO;
        return;
    }
    _messageErrorLabel.hidden = YES;

    if ([text isEqualToString:_config.messages.firstObject.text]) {
        return;
    }

    CWConfig *config = [self configWithNetworks:_config.networks
                                          mode:_config.mode
                                      messages:[self messagesByReplacingFirstText:text]];
    NSError *error = nil;
    if (![_configStore saveConfig:config error:&error]) {
        [self presentSaveError:error];
        [self rollbackToStoredConfig];
        return;
    }
    _config = config;
    [self.delegate settingsController:self didChangeConfig:_config];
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
            if (state.ssid.length == 0) {
                return @"已连接 Wi-Fi，但无法获取网络名称（可能是隐藏网络）。";
            }
            NSString *networkLine = [NSString stringWithFormat:@"当前网络：%@", state.ssid];
            NSString *resultLine;
            if (_config.networks.count == 0) {
                resultLine = @"未配置受监控网络";
            } else if (_isMatched) {
                resultLine = @"已命中受监控网络，正在显示网络安全警告";
            } else {
                resultLine = @"已监控，未命中受监控网络";
            }
            return [NSString stringWithFormat:@"%@\n%@", networkLine, resultLine];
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
