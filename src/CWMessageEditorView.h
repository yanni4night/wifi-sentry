#import <AppKit/AppKit.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

/// 文案库编辑器：文案列表 + 添加/编辑/删除；新增与编辑在弹窗（sheet）中进行。
/// 视图自己持有 UI 状态；外部只提供数据，并通过 onMessagesChanged 接收变更。
@interface CWMessageEditorView : NSView
- (instancetype)initWithMessages:(NSArray<CWMessage *> *)messages
                inUseMessageIDs:(NSSet<NSString *> *)inUseMessageIDs;
@property (nonatomic, copy, nullable) void (^onMessagesChanged)(NSArray<CWMessage *> *messages);
- (void)updateMessages:(NSArray<CWMessage *> *)messages
       inUseMessageIDs:(NSSet<NSString *> *)inUseMessageIDs;
@end

NS_ASSUME_NONNULL_END
