#import "AppDelegate.h"

#import "CWWiFiMonitor.h"
#import "CWWiFiProbe.h"
#import "CWStatusItemController.h"

@interface AppDelegate () <CWWiFiMonitorDelegate, CWStatusItemControllerDelegate>
@end

@implementation AppDelegate {
    CWWiFiMonitor *_monitor;
    CWStatusItemController *_statusItemController;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    _statusItemController = [[CWStatusItemController alloc] initWithDelegate:self];

    _monitor = [[CWWiFiMonitor alloc] initWithProbe:[CWSystemWiFiProbe new]];
    _monitor.delegate = self;
    [_monitor start];
}

- (void)wifiMonitor:(CWWiFiMonitor *)monitor didUpdateState:(CWWiFiState *)state {
    [_statusItemController updateWithState:state isMatched:NO isConfigured:NO];
}

- (void)statusItemQuit:(CWStatusItemController *)controller {
    [NSApp terminate:nil];
}

@end
