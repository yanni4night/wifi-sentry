#import <Foundation/Foundation.h>

#import "CWDecision.h"
#import "CWLoginItemManager.h"

NS_ASSUME_NONNULL_BEGIN

@class CWStatusItemController;

@protocol CWStatusItemControllerDelegate <NSObject>
- (void)statusItemOpenSettings:(CWStatusItemController *)controller;
- (void)statusItemToggleLoginItem:(CWStatusItemController *)controller;
- (void)statusItemDidRequestLoginItemRefresh:(CWStatusItemController *)controller;
- (void)statusItemQuit:(CWStatusItemController *)controller;
@end

@interface CWStatusItemController : NSObject
- (instancetype)initWithDelegate:(id<CWStatusItemControllerDelegate>)delegate;
@property (nonatomic, weak, nullable) id<CWStatusItemControllerDelegate> delegate;
- (void)updateWithState:(CWWiFiState *)state isMatched:(BOOL)isMatched isConfigured:(BOOL)isConfigured;
- (void)updateLoginItemStatus:(CWLoginItemStatus)status;
@end

NS_ASSUME_NONNULL_END
