#import <Foundation/Foundation.h>

#import "CWConfigStore.h"
#import "CWDecision.h"
#import "CWLoginItemManager.h"

NS_ASSUME_NONNULL_BEGIN

@class CWSettingsWindowController;

@protocol CWSettingsWindowControllerDelegate <NSObject>
- (void)settingsController:(CWSettingsWindowController *)controller didChangeConfig:(CWConfig *)config;
- (void)settingsControllerDidRequestRetry:(CWSettingsWindowController *)controller;
- (void)settingsControllerDidRequestToggleLoginItem:(CWSettingsWindowController *)controller;
@end

@interface CWSettingsWindowController : NSObject
- (instancetype)initWithConfigStore:(CWConfigStore *)configStore
                       loginManager:(CWLoginItemManager *)loginManager;
@property (nonatomic, weak, nullable) id<CWSettingsWindowControllerDelegate> delegate;
- (void)showWindow:(nullable id)sender;
- (void)updateWithState:(CWWiFiState *)state isMatched:(BOOL)isMatched;
- (void)updateLoginItemStatus:(CWLoginItemStatus)status;
@end

NS_ASSUME_NONNULL_END
