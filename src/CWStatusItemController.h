#import <Foundation/Foundation.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

@class CWStatusItemController;

@protocol CWStatusItemControllerDelegate <NSObject>
- (void)statusItemOpenSettings:(CWStatusItemController *)controller;
- (void)statusItemToggleLoginItem:(CWStatusItemController *)controller;
- (void)statusItemQuit:(CWStatusItemController *)controller;
@end

@interface CWStatusItemController : NSObject
- (instancetype)initWithDelegate:(id<CWStatusItemControllerDelegate>)delegate;
- (void)updateWithState:(CWWiFiState *)state isMatched:(BOOL)isMatched isConfigured:(BOOL)isConfigured;
- (void)updateLoginItemEnabled:(BOOL)enabled;
@end

NS_ASSUME_NONNULL_END
