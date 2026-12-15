#import "CWWiFiMonitor.h"

#import <AppKit/AppKit.h>

static const NSTimeInterval CWDefaultPollInterval = 2.0;

@implementation CWWiFiMonitor {
    id<CWWiFiProbe> _probe;
    CWWiFiState *_state;
    NSTimer *_timer;
    id _wakeObserver;
    BOOL _running;
    NSTimeInterval _pollInterval;
}

- (instancetype)initWithProbe:(id<CWWiFiProbe>)probe {
    if ((self = [super init])) {
        _probe = probe;
        _pollInterval = CWDefaultPollInterval;
    }
    return self;
}

- (void)dealloc {
    [self stop];
}

- (CWWiFiState *)state {
    return _state;
}

- (CWWiFiSecurity)security {
    return _state.security;
}

- (NSTimeInterval)pollInterval {
    return _pollInterval;
}

- (void)setPollInterval:(NSTimeInterval)pollInterval {
    _pollInterval = pollInterval;
    if (_running) {
        [self restartTimer];
    }
}

- (void)start {
    if (_running) {
        return;
    }
    _running = YES;
    [self checkNow];
    [self restartTimer];

    __weak typeof(self) weakSelf = self;
    _wakeObserver = [NSWorkspace.sharedWorkspace.notificationCenter
        addObserverForName:NSWorkspaceDidWakeNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *note) {
                    [weakSelf checkNow];
                }];
}

- (void)stop {
    _running = NO;
    [_timer invalidate];
    _timer = nil;
    if (_wakeObserver != nil) {
        [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:_wakeObserver];
        _wakeObserver = nil;
    }
}

- (void)restartTimer {
    [_timer invalidate];
    __weak typeof(self) weakSelf = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:_pollInterval
                                            repeats:YES
                                              block:^(NSTimer *timer) {
                                                  [weakSelf checkNow];
                                              }];
}

- (void)checkNow {
    CWWiFiState *state = [self readCurrentState];
    BOOL changed = _state == nil || ![_state isEqualToState:state];
    _state = state;
    if (changed) {
        [self.delegate wifiMonitor:self didUpdateState:state];
    }
}

- (CWWiFiState *)readCurrentState {
    NSString *interfaceName = [_probe interfaceName];
    if (interfaceName == nil) {
        return [CWWiFiState stateWithKind:CWWiFiStateKindUnavailable
                                    ssid:nil
                                  detail:@"未找到 Wi-Fi 接口"];
    }
    if (![_probe isPowerOn]) {
        return [CWWiFiState stateWithKind:CWWiFiStateKindWiFiOff
                                    ssid:nil
                                  detail:@"Wi-Fi 已关闭"];
    }
    NSString *output = [_probe readSSIDOutputForInterface:interfaceName];
    if (output == nil) {
        return [CWWiFiState stateWithKind:CWWiFiStateKindUnavailable
                                    ssid:nil
                                  detail:@"无法执行 networksetup 读取 Wi-Fi 名称"];
    }
    CWWiFiState *state = CWParseNetworksetupOutput(output);
    if (state.kind != CWWiFiStateKindConnected) {
        return state;
    }
    // 安全类型只在已连接时有意义；未连接时保持 Unknown。
    return [CWWiFiState stateWithKind:state.kind
                                ssid:state.ssid
                            security:[_probe security]
                              detail:state.detail];
}

@end
