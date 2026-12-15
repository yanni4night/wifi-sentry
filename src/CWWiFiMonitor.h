#import <Foundation/Foundation.h>

#import "CWDecision.h"
#import "CWWiFiProbe.h"

NS_ASSUME_NONNULL_BEGIN

@class CWWiFiMonitor;

@protocol CWWiFiMonitorDelegate <NSObject>
- (void)wifiMonitor:(CWWiFiMonitor *)monitor didUpdateState:(CWWiFiState *)state;
@end

@interface CWWiFiMonitor : NSObject
- (instancetype)initWithProbe:(id<CWWiFiProbe>)probe;
@property (nonatomic, weak, nullable) id<CWWiFiMonitorDelegate> delegate;
@property (nonatomic, readonly, nullable) CWWiFiState *state;
@property (nonatomic, readonly) CWWiFiSecurity security;
@property (nonatomic) NSTimeInterval pollInterval; // 默认 2.0
- (void)start;
- (void)stop;
- (void)checkNow;
@end

NS_ASSUME_NONNULL_END
