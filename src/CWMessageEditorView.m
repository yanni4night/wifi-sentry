#import "CWMessageEditorView.h"

static const CGFloat CWMessageListHeight = 96;
static const CGFloat CWMessageEditorHeight = 80;
static const CGFloat CWMessageListRowInset = 4;
static const CGFloat CWMessageEditorSpacing = 8;
static const CGFloat CWMessageRowMinimumHeight = 22;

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
    NSTextView *_textView;
    NSString *_loadedMessageID;
    NSButton *_deleteButton;
    NSTextField *_countLabel;
    NSTextField *_errorLabel;
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        [self buildSubviews];
        [self updateMessages:@[] inUseMessageIDs:[NSSet set]];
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

    // 初始宽度取 0：滚动视图从 0 宽开始布局，宽度可伸缩的文本视图会随裁剪视图一起长到正确宽度。
    _textView = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 0, CWMessageEditorHeight)];
    _textView.font = [NSFont systemFontOfSize:13];
    _textView.delegate = self;
    _textView.richText = NO;
    _textView.allowsUndo = YES;
    _textView.autoresizingMask = NSViewWidthSizable;
    _textView.minSize = NSMakeSize(0, CWMessageEditorHeight);
    _textView.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    _textView.verticallyResizable = YES;
    _textView.horizontallyResizable = NO;
    _textView.textContainer.widthTracksTextView = YES;
    _textView.textContainer.containerSize = NSMakeSize(0, CGFLOAT_MAX);

    NSScrollView *editorScrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    editorScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    editorScrollView.hasVerticalScroller = YES;
    editorScrollView.autohidesScrollers = YES;
    editorScrollView.borderType = NSBezelBorder;
    editorScrollView.documentView = _textView;
    [editorScrollView.heightAnchor constraintEqualToConstant:CWMessageEditorHeight].active = YES;

    NSButton *addButton = [NSButton buttonWithTitle:@"添加" target:self action:@selector(addMessage:)];
    _deleteButton = [NSButton buttonWithTitle:@"删除" target:self action:@selector(deleteMessage:)];
    NSStackView *buttonRow = [NSStackView stackViewWithViews:@[addButton, _deleteButton]];
    buttonRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    buttonRow.alignment = NSLayoutAttributeCenterY;
    buttonRow.spacing = CWMessageEditorSpacing;

    NSTextField *hintLabel = [NSTextField labelWithString:@"{WIFI_NAME} 会替换为当前网络名称"];
    hintLabel.font = [NSFont systemFontOfSize:11];
    hintLabel.textColor = NSColor.secondaryLabelColor;

    _countLabel = [NSTextField labelWithString:@""];
    _countLabel.font = [NSFont systemFontOfSize:11];
    _countLabel.textColor = NSColor.secondaryLabelColor;

    _errorLabel = [NSTextField labelWithString:@""];
    _errorLabel.font = [NSFont systemFontOfSize:11];
    _errorLabel.textColor = NSColor.systemRedColor;
    _errorLabel.hidden = YES;

    NSStackView *stack = [NSStackView stackViewWithViews:@[
        listScrollView, editorScrollView, buttonRow, hintLabel, _countLabel, _errorLabel,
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
    if (_messages.count == 0) {
        [_messages addObject:[CWMessage messageWithIdentifier:NSUUID.UUID.UUIDString
                                                         text:CWDefaultMessageText]];
    }
    _inUseMessageIDs = [inUseMessageIDs copy] ?: [NSSet set];

    if (_selectedMessageID == nil || CWMessageWithIdentifier(_messages, _selectedMessageID) == nil) {
        _selectedMessageID = _messages.firstObject.identifier;
    }

    [self reloadMessageList];
    [self loadSelectedMessageIntoEditor];
    [self updateDeleteButton];
}

- (CWMessage *)selectedMessage {
    if (_selectedMessageID != nil) {
        CWMessage *message = CWMessageWithIdentifier(_messages, _selectedMessageID);
        if (message != nil) {
            return message;
        }
    }
    return _messages.firstObject;
}

- (NSUInteger)selectedIndex {
    NSUInteger index = 0;
    for (CWMessage *message in _messages) {
        if (_selectedMessageID != nil && [message.identifier isEqualToString:_selectedMessageID]) {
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
        [_rowButtons addObject:row];
        [self updateRow:row forMessage:message selected:[message.identifier isEqualToString:_selectedMessageID]];
        index += 1;
    }
}

- (void)updateRow:(NSButton *)row forMessage:(CWMessage *)message selected:(BOOL)selected {
    NSString *summary = [message.text stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    NSMutableParagraphStyle *paragraph = [[NSMutableParagraphStyle alloc] init];
    paragraph.lineBreakMode = NSLineBreakByTruncatingTail;
    NSDictionary<NSAttributedStringKey, id> *attributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:12],
        NSForegroundColorAttributeName: selected ? NSColor.alternateSelectedControlTextColor : NSColor.labelColor,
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
    CWMessage *message = _messages[index];
    if ([message.identifier isEqualToString:_selectedMessageID]) {
        return;
    }
    _selectedMessageID = message.identifier;
    [self refreshRowSelection];
    [self loadSelectedMessageIntoEditor];
}

#pragma mark - Editor

- (void)loadSelectedMessageIntoEditor {
    CWMessage *message = [self selectedMessage];
    NSString *text = message.text ?: @"";
    if (message.identifier != nil && ![_loadedMessageID isEqualToString:message.identifier]) {
        // 切换文案时清空撤销栈：否则 ⌘Z 可能把上一条文案的内容回放到当前文案并保存。
        [_textView.undoManager removeAllActions];
        _loadedMessageID = message.identifier;
    }
    if (![_textView.string isEqualToString:text]) {
        _textView.string = text;
        _textView.font = [NSFont systemFontOfSize:13];
        [_textView setSelectedRange:NSMakeRange(text.length, 0)];
    }
    [self updateCountForLength:_textView.string.length];
    _errorLabel.hidden = YES;
}

- (void)updateCountForLength:(NSUInteger)length {
    _countLabel.stringValue = [NSString stringWithFormat:@"%lu / %lu",
                               (unsigned long)length,
                               (unsigned long)CWMaxMessageTextLength];
}

- (void)showError:(NSString *)message {
    _errorLabel.stringValue = message;
    _errorLabel.hidden = NO;
}

- (BOOL)textView:(NSTextView *)textView
    shouldChangeTextInRange:(NSRange)affectedCharRange
    replacementString:(NSString *)replacementString {
    if (textView != _textView) {
        return YES;
    }
    NSUInteger currentLength = textView.string.length;
    NSUInteger removedLength = MIN(affectedCharRange.length, currentLength);
    NSUInteger newLength = currentLength - removedLength + replacementString.length;
    if (newLength <= CWMaxMessageTextLength) {
        return YES;
    }
    // 超限时拒绝整段输入（而不是静默截断），并在提示区域说明原因。
    NSBeep();
    [self showError:[NSString stringWithFormat:@"最多 %lu 字", (unsigned long)CWMaxMessageTextLength]];
    return NO;
}

- (void)textDidChange:(NSNotification *)notification {
    if (notification.object != _textView) {
        return;
    }
    // 输入法组字（marked text）期间 AppKit 也会发 textDidChange：此时拼音等片段尚未确认，
    // 不能校验、保存或通知，否则会把组字中间态写进配置。
    if (_textView.hasMarkedText) {
        return;
    }

    NSString *text = _textView.string;
    [self updateCountForLength:text.length];

    if (!CWIsValidMessageText(text)) {
        NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (trimmed.length == 0) {
            [self showError:@"文案不能为空"];
        } else {
            [self showError:[NSString stringWithFormat:@"最多 %lu 字", (unsigned long)CWMaxMessageTextLength]];
        }
        return;
    }
    _errorLabel.hidden = YES;

    NSUInteger index = [self selectedIndex];
    if (index == NSNotFound) {
        return;
    }
    CWMessage *current = _messages[index];
    if ([current.text isEqualToString:text]) {
        return;
    }
    _messages[index] = [CWMessage messageWithIdentifier:current.identifier text:text];
    if (index < _rowButtons.count) {
        [self updateRow:_rowButtons[index] forMessage:_messages[index] selected:YES];
    }
    [self notifyMessagesChanged];
}

#pragma mark - Actions

- (void)addMessage:(id)sender {
    CWMessage *message = [CWMessage messageWithIdentifier:NSUUID.UUID.UUIDString
                                                     text:@"新提醒：{WIFI_NAME}"];
    [_messages addObject:message];
    _selectedMessageID = message.identifier;
    [self reloadMessageList];
    [self loadSelectedMessageIntoEditor];
    [self updateDeleteButton];
    [self notifyMessagesChanged];
    [_textView.window makeFirstResponder:_textView];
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
        alert.informativeText = @"该文案正被网络使用，请先修改这些网络。";
        [alert runModal];
        return;
    }

    [_messages removeObjectAtIndex:index];
    NSUInteger nextIndex = MIN(index, _messages.count - 1);
    _selectedMessageID = _messages[nextIndex].identifier;
    [self reloadMessageList];
    [self loadSelectedMessageIntoEditor];
    [self updateDeleteButton];
    [self notifyMessagesChanged];
}

- (void)updateDeleteButton {
    _deleteButton.enabled = _messages.count > 1;
}

- (void)notifyMessagesChanged {
    if (self.onMessagesChanged != nil) {
        self.onMessagesChanged([_messages copy]);
    }
}

@end
