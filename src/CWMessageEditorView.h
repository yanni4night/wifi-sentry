#import <AppKit/AppKit.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

/// 文案库编辑器：文案列表 + 多行编辑框 + 添加/删除。
/// 视图自己持有 UI 状态；外部只提供数据，并通过 onMessagesChanged 接收变更。
@interface CWMessageEditorView : NSView
- (instancetype)initWithMessages:(NSArray<CWMessage *> *)messages
                inUseMessageIDs:(NSSet<NSString *> *)inUseMessageIDs;
@property (nonatomic, copy, nullable) void (^onMessagesChanged)(NSArray<CWMessage *> *messages);
- (void)updateMessages:(NSArray<CWMessage *> *)messages
       inUseMessageIDs:(NSSet<NSString *> *)inUseMessageIDs;
@end

NS_ASSUME_NONNULL_END
