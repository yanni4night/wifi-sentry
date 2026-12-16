#import "CWMessageEditorView.h"

static const CGFloat CWMessageListHeight = 150;
static const CGFloat CWMessageListRowInset = 4;
static const CGFloat CWMessageEditorSpacing = 8;
static const CGFloat CWMessageRowMinimumHeight = 22;
static const CGFloat CWMessageSheetWidth = 420;
static const CGFloat CWMessageSheetEditorHeight = 140;

// 列表的文档视图从顶部开始排布；NSView 默认坐标原点在左下角。
@interface CWMessageEditorDocumentView : NSView
@end

@implementation CWMessageEditorDocumentView
- (BOOL)isFlipped {
    return YES;
}
@end

@interface CWMessageEditorView () <NSTextViewDelegate>
@end

@implementation CWMessageEditorView {
    NSMutableArray<CWMessage *> *_messages;
    NSSet<NSString *> *_inUseMessageIDs;
    NSString *_selectedMessageID;

    NSStackView *_listStack;
    NSMutableArray<NSButton *> *_rowButtons;
    NSButton *_editButton;
    NSButton *_deleteButton;

    // 编辑弹窗中的控件；弹窗关闭后全部置空。
    NSTextView *_sheetTextView;
    NSButton *_sheetSaveButton;
    NSTextField *_sheetCountLabel;
    NSString *_sheetMessageID;
    BOOL _sheetIsNew;
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        [self buildSubviews];
    }
    return self;
}

- (instancetype)initWithMessages:(NSArray<CWMessage *> *)messages
                inUseMessageIDs:(NSSet<NSString *> *)inUseMessageIDs {
    self = [self initWithFrame:NSZeroRect];
    if (self) {
        [self updateMessages:messages inUseMessageIDs:inUseMessageIDs];
    }
    return self;
}

#pragma mark - Subviews

- (void)buildSubviews {
    self.translatesAutoresizingMaskIntoConstraints = NO;

    _listStack = [NSStackView stackViewWithViews:@[]];
    _listStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    _listStack.alignment = NSLayoutAttributeWidth;
    _listStack.spacing = 2;
    _listStack.edgeInsets = NSEdgeInsetsMake(CWMessageListRowInset, CWMessageListRowInset,
                                            CWMessageListRowInset, CWMessageListRowInset);

    NSScrollView *listScrollView = [self scrollViewWithDocument:_listStack];
    [listScrollView.heightAnchor constraintEqualToConstant:CWMessageListHeight].active = YES;

    NSButton *addButton = [NSButton buttonWithTitle:@"添加" target:self action:@selector(addMessage:)];
    _editButton = [NSButton buttonWithTitle:@"编辑" target:self action:@selector(editMessage:)];
    _deleteButton = [NSButton buttonWithTitle:@"删除" target:self action:@selector(deleteMessage:)];
    NSStackView *buttonRow = [NSStackView stackViewWithViews:@[addButton, _editButton, _deleteButton]];
    buttonRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    buttonRow.alignment = NSLayoutAttributeCenterY;
    buttonRow.spacing = CWMessageEditorSpacing;

    NSTextField *hintLabel = [NSTextField labelWithString:@"双击条目或点“编辑”修改；{WIFI_NAME} 会替换为当前网络名称"];
    hintLabel.font = [NSFont systemFontOfSize:11];
    hintLabel.textColor = NSColor.secondaryLabelColor;
    hintLabel.lineBreakMode = NSLineBreakByTruncatingTail;

    NSStackView *stack = [NSStackView stackViewWithViews:@[
        listScrollView, buttonRow, hintLabel,
    ]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeWidth;
    stack.spacing = CWMessageEditorSpacing;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:self.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
    ]];

    [self updateButtons];
}

- (NSScrollView *)scrollViewWithDocument:(NSView *)documentView {
    NSScrollView *scrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.hasVerticalScroller = YES;
    scrollView.autohidesScrollers = YES;
    scrollView.borderType = NSBezelBorder;

    CWMessageEditorDocumentView *flippedDocument = [[CWMessageEditorDocumentView alloc] initWithFrame:NSZeroRect];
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

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    // 选中行的背景是 CALayer 颜色，不随外观自动解析，切换深浅色时重建一次。
    [self refreshRowSelection];
}

#pragma mark - Data

- (void)updateMessages:(NSArray<CWMessage *> *)messages
       inUseMessageIDs:(NSSet<NSString *> *)inUseMessageIDs {
    _messages = [messages mutableCopy] ?: [NSMutableArray array];
    _inUseMessageIDs = [inUseMessageIDs copy] ?: [NSSet set];

    if (_selectedMessageID == nil || CWMessageWithIdentifier(_messages, _selectedMessageID) == nil) {
        _selectedMessageID = _messages.firstObject.identifier;
    }

    [self reloadMessageList];
    [self updateButtons];
}

- (NSUInteger)selectedIndex {
    return [self indexOfMessageID:_selectedMessageID];
}

- (NSUInteger)indexOfMessageID:(NSString *)messageID {
    NSUInteger index = 0;
    for (CWMessage *message in _messages) {
        if (messageID != nil && [message.identifier isEqualToString:messageID]) {
            return index;
        }
        index += 1;
    }
    return NSNotFound;
}

#pragma mark - List

- (void)reloadMessageList {
    for (NSView *view in [_listStack.arrangedSubviews copy]) {
        [_listStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }

    _rowButtons = [NSMutableArray array];
    NSUInteger index = 0;
    for (CWMessage *message in _messages) {
        NSButton *row = [[NSButton alloc] initWithFrame:NSZeroRect];
        row.bordered = NO;
        row.alignment = NSTextAlignmentLeft;
        row.tag = (NSInteger)index;
        row.target = self;
        row.action = @selector(messageRowPressed:);
        row.translatesAutoresizingMaskIntoConstraints = NO;
        row.wantsLayer = YES;
        row.layer.cornerRadius = 4;
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:CWMessageRowMinimumHeight].active = YES;
        [row setContentHuggingPriority:NSLayoutPriorityDefaultLow
                       forOrientation:NSLayoutConstraintOrientationHorizontal];

        [_listStack addArrangedSubview:row];
        // 列表是竖向堆栈，行必须显式拉满宽度，否则选中背景只包住文字。
        [row.widthAnchor constraintEqualToAnchor:_listStack.widthAnchor
                                        constant:-2 * CWMessageListRowInset].active = YES;
        [_rowButtons addObject:row];
        [self updateRow:row forMessage:message selected:[message.identifier isEqualToString:_selectedMessageID]];
        index += 1;
    }
}

- (void)updateRow:(NSButton *)row forMessage:(CWMessage *)message selected:(BOOL)selected {
    NSString *summary = [[message.text stringByReplacingOccurrencesOfString:@"\n" withString:@" "]
        stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
    NSMutableParagraphStyle *paragraph = [[NSMutableParagraphStyle alloc] init];
    paragraph.lineBreakMode = NSLineBreakByTruncatingTail;
    NSDictionary<NSAttributedStringKey, id> *attributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:12],
        // 选中行是我们自己画的蓝底，固定用白字（alternateSelectedControlTextColor 在非 key 窗口会变黑）。
        NSForegroundColorAttributeName: selected ? NSColor.whiteColor : NSColor.labelColor,
        NSParagraphStyleAttributeName: paragraph,
    };
    row.attributedTitle = [[NSAttributedString alloc] initWithString:summary attributes:attributes];
    row.toolTip = message.text;
    row.layer.backgroundColor = selected
        ? NSColor.selectedContentBackgroundColor.CGColor
        : NSColor.clearColor.CGColor;
}

- (void)refreshRowSelection {
    NSUInteger index = 0;
    for (NSButton *row in _rowButtons) {
        if (index >= _messages.count) {
            break;
        }
        CWMessage *message = _messages[index];
        [self updateRow:row forMessage:message selected:[message.identifier isEqualToString:_selectedMessageID]];
        index += 1;
    }
}

- (void)messageRowPressed:(NSButton *)sender {
    NSUInteger index = (NSUInteger)sender.tag;
    if (index >= _messages.count) {
        return;
    }
    _selectedMessageID = _messages[index].identifier;
    [self refreshRowSelection];
    [self updateButtons];
    if (NSApp.currentEvent.clickCount == 2) {
        [self presentEditorForMessageID:_selectedMessageID];
    }
}

#pragma mark - Actions

- (void)addMessage:(id)sender {
    [self presentEditorForMessageID:nil];
}

- (void)editMessage:(id)sender {
    if ([self selectedIndex] != NSNotFound) {
        [self presentEditorForMessageID:_selectedMessageID];
    }
}

- (void)deleteMessage:(id)sender {
    if (_messages.count <= 1) {
        return;
    }
    NSUInteger index = [self selectedIndex];
    if (index == NSNotFound) {
        return;
    }
    CWMessage *message = _messages[index];
    if ([_inUseMessageIDs containsObject:message.identifier]) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.alertStyle = NSAlertStyleWarning;
        alert.messageText = @"无法删除文案";
        alert.informativeText = @"该文案正被网络或开放网络提醒使用，请先修改这些引用。";
        [alert runModal];
        return;
    }

    [_messages removeObjectAtIndex:index];
    NSUInteger nextIndex = MIN(index, _messages.count - 1);
    _selectedMessageID = _messages.count > 0 ? _messages[nextIndex].identifier : nil;
    [self reloadMessageList];
    [self updateButtons];
    [self notifyMessagesChanged];
}

- (void)updateButtons {
    _editButton.enabled = [self selectedIndex] != NSNotFound;
    _deleteButton.enabled = _messages.count > 1;
}

- (void)notifyMessagesChanged {
    if (self.onMessagesChanged != nil) {
        self.onMessagesChanged([_messages copy]);
    }
}

#pragma mark - Edit sheet

- (void)presentEditorForMessageID:(NSString *)messageID {
    if (self.window == nil) {
        return;
    }
    CWMessage *existing = messageID != nil ? CWMessageWithIdentifier(_messages, messageID) : nil;
    if (messageID != nil && existing == nil) {
        return;
    }

    _sheetIsNew = (existing == nil);
    _sheetMessageID = existing.identifier ?: NSUUID.UUID.UUIDString;
    NSString *text = existing.text ?: @"新提醒：{WIFI_NAME}";

    NSScrollView *editorScrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 30, CWMessageSheetWidth, CWMessageSheetEditorHeight)];
    editorScrollView.autoresizingMask = NSViewWidthSizable;
    editorScrollView.hasVerticalScroller = YES;
    editorScrollView.autohidesScrollers = YES;
    editorScrollView.borderType = NSBezelBorder;

    NSTextView *textView = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, CWMessageSheetWidth, CWMessageSheetEditorHeight)];
    textView.font = [NSFont systemFontOfSize:13];
    textView.delegate = self;
    textView.richText = NO;
    textView.allowsUndo = YES;
    textView.autoresizingMask = NSViewWidthSizable;
    textView.minSize = NSMakeSize(0, CWMessageSheetEditorHeight);
    textView.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    textView.verticallyResizable = YES;
    textView.horizontallyResizable = NO;
    textView.textContainer.widthTracksTextView = YES;
    textView.textContainer.containerSize = NSMakeSize(0, CGFLOAT_MAX);
    editorScrollView.documentView = textView;
    _sheetTextView = textView;

    NSTextField *hintLabel = [NSTextField labelWithString:@"{WIFI_NAME} 会替换为当前网络名称"];
    hintLabel.font = [NSFont systemFontOfSize:11];
    hintLabel.textColor = NSColor.secondaryLabelColor;
    hintLabel.frame = NSMakeRect(0, 8, CWMessageSheetWidth - 110, 16);
    hintLabel.autoresizingMask = NSViewMaxXMargin;

    NSTextField *countLabel = [NSTextField labelWithString:@""];
    countLabel.font = [NSFont systemFontOfSize:11];
    countLabel.textColor = NSColor.secondaryLabelColor;
    countLabel.alignment = NSTextAlignmentRight;
    countLabel.frame = NSMakeRect(CWMessageSheetWidth - 100, 8, 100, 16);
    countLabel.autoresizingMask = NSViewMinXMargin;
    _sheetCountLabel = countLabel;

    NSView *accessory = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, CWMessageSheetWidth, 30 + CWMessageSheetEditorHeight)];
    [accessory addSubview:editorScrollView];
    [accessory addSubview:hintLabel];
    [accessory addSubview:countLabel];

    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = existing == nil ? @"新建文案" : @"编辑文案";
    alert.accessoryView = accessory;
    [alert addButtonWithTitle:@"保存"];
    [alert addButtonWithTitle:@"取消"];
    _sheetSaveButton = alert.buttons.firstObject;

    [textView setString:text];
    [textView setSelectedRange:NSMakeRange(text.length, 0)];
    [self updateSheetState];

    __weak typeof(self) weakSelf = self;
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        CWMessageEditorView *strongSelf = weakSelf;
        if (strongSelf == nil) {
            return;
        }
        if (response == NSAlertFirstButtonReturn) {
            [strongSelf applySheetText];
        }
        [strongSelf clearSheetState];
    }];

    // 弹窗出现后把焦点放进文本框。
    dispatch_async(dispatch_get_main_queue(), ^{
        CWMessageEditorView *strongSelf = weakSelf;
        if (strongSelf == nil) {
            return;
        }
        [strongSelf.window makeFirstResponder:strongSelf->_sheetTextView];
    });
}

- (void)updateSheetState {
    NSString *text = _sheetTextView.string ?: @"";
    _sheetCountLabel.stringValue = [NSString stringWithFormat:@"%lu / %lu",
                                   (unsigned long)text.length,
                                   (unsigned long)CWMaxMessageTextLength];
    _sheetSaveButton.enabled = CWIsValidMessageText(text);
}

- (void)applySheetText {
    NSString *text = _sheetTextView.string;
    if (!CWIsValidMessageText(text) || _sheetMessageID == nil) {
        return;
    }
    if (_sheetIsNew) {
        [_messages addObject:[CWMessage messageWithIdentifier:_sheetMessageID text:text]];
    } else {
        NSUInteger index = [self indexOfMessageID:_sheetMessageID];
        if (index == NSNotFound) {
            return;
        }
        _messages[index] = [CWMessage messageWithIdentifier:_sheetMessageID text:text];
    }
    _selectedMessageID = _sheetMessageID;
    [self reloadMessageList];
    [self updateButtons];
    [self notifyMessagesChanged];
}

- (void)clearSheetState {
    _sheetTextView = nil;
    _sheetSaveButton = nil;
    _sheetCountLabel = nil;
    _sheetMessageID = nil;
}

#pragma mark - NSTextViewDelegate

- (BOOL)textView:(NSTextView *)textView
    shouldChangeTextInRange:(NSRange)affectedCharRange
    replacementString:(NSString *)replacementString {
    if (textView != _sheetTextView) {
        return YES;
    }
    NSUInteger currentLength = textView.string.length;
    NSUInteger removedLength = MIN(affectedCharRange.length, currentLength);
    NSUInteger newLength = currentLength - removedLength + replacementString.length;
    if (newLength <= CWMaxMessageTextLength) {
        return YES;
    }
    // 超限时拒绝整段输入（而不是静默截断）。
    NSBeep();
    return NO;
}

- (void)textDidChange:(NSNotification *)notification {
    if (notification.object != _sheetTextView) {
        return;
    }
    // 输入法组字期间不更新保存状态，避免把拼音中间态当作可保存文案。
    if (_sheetTextView.hasMarkedText) {
        return;
    }
    [self updateSheetState];
}

@end
