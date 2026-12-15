#import <Foundation/Foundation.h>

#import "CWDecision.h"

NS_ASSUME_NONNULL_BEGIN

@class CWStatusItemController;

@protocol CWStatusItemControllerDelegate <NSObject>
- (void)statusItemQuit:(CWStatusItemController *)controller;
@end

@interface CWStatusItemController : NSObject
- (instancetype)initWithDelegate:(id<CWStatusItemControllerDelegate>)delegate;
- (void)updateWithState:(CWWiFiState *)state isMatched:(BOOL)isMatched isConfigured:(BOOL)isConfigured;
@end

NS_ASSUME_NONNULL_END
