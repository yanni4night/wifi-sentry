#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWWiFiMonitor.h"

@interface FakeWiFiProbe : NSObject <CWWiFiProbe>
@property (nonatomic, copy) NSString *interfaceName;
@property (nonatomic) BOOL powerOn;
@property (nonatomic) CWWiFiSecurity security;
@property (nonatomic, copy) NSString *ssidOutput; // nil 表示读取失败
@end

@implementation FakeWiFiProbe
- (BOOL)isPowerOn { return self.powerOn; }
- (NSString *)readSSIDOutputForInterface:(NSString *)interfaceName { return self.ssidOutput; }
@end

@interface StateCapturingDelegate : NSObject <CWWiFiMonitorDelegate>
@property (nonatomic, strong) NSMutableArray<CWWiFiState *> *states;
@end

@implementation StateCapturingDelegate
- (instancetype)init {
    if ((self = [super init])) { _states = [NSMutableArray array]; }
    return self;
}
- (void)wifiMonitor:(CWWiFiMonitor *)monitor didUpdateState:(CWWiFiState *)state {
    [self.states addObject:state];
}
@end

static FakeWiFiProbe *connectedProbe(void) {
    FakeWiFiProbe *probe = [FakeWiFiProbe new];
    probe.interfaceName = @"en0";
    probe.powerOn = YES;
    probe.ssidOutput = @"Current Wi-Fi Network: Corp\n";
    return probe;
}

static void testReportsConnectedState(void) {
    CWWiFiMonitor *monitor = [[CWWiFiMonitor alloc] initWithProbe:connectedProbe()];
    StateCapturingDelegate *delegate = [StateCapturingDelegate new];
    monitor.delegate = delegate;

    [monitor checkNow];
    CWAssertEqualIntegers(monitor.state.kind, CWWiFiStateKindConnected);
    CWAssertEqualObjects(monitor.state.ssid, @"Corp");
    CWAssertEqualIntegers(delegate.states.count, 1);
}

static void testClearsSSIDWhenPowerTurnsOff(void) {
    FakeWiFiProbe *probe = connectedProbe();
    CWWiFiMonitor *monitor = [[CWWiFiMonitor alloc] initWithProbe:probe];
    [monitor checkNow];
    CWAssertEqualIntegers(monitor.state.kind, CWWiFiStateKindConnected);

    probe.powerOn = NO;
    [monitor checkNow];
    CWAssertEqualIntegers(monitor.state.kind, CWWiFiStateKindWiFiOff);
    CWAssertTrue(monitor.state.ssid == nil);
}

static void testNoInterfaceIsUnavailable(void) {
    FakeWiFiProbe *probe = connectedProbe();
    probe.interfaceName = nil;
    CWWiFiMonitor *monitor = [[CWWiFiMonitor alloc] initWithProbe:probe];
    [monitor checkNow];
    CWAssertEqualIntegers(monitor.state.kind, CWWiFiStateKindUnavailable);
}

static void testReadFailureIsUnavailable(void) {
    FakeWiFiProbe *probe = connectedProbe();
    probe.ssidOutput = nil;
    CWWiFiMonitor *monitor = [[CWWiFiMonitor alloc] initWithProbe:probe];
    [monitor checkNow];
    CWAssertEqualIntegers(monitor.state.kind, CWWiFiStateKindUnavailable);
}

static void testNotifiesOnlyWhenStateChanges(void) {
    FakeWiFiProbe *probe = connectedProbe();
    CWWiFiMonitor *monitor = [[CWWiFiMonitor alloc] initWithProbe:probe];
    StateCapturingDelegate *delegate = [StateCapturingDelegate new];
    monitor.delegate = delegate;

    [monitor checkNow];
    [monitor checkNow];
    CWAssertEqualIntegers(delegate.states.count, 1);

    probe.ssidOutput = @"Current Wi-Fi Network: Other\n";
    [monitor checkNow];
    CWAssertEqualIntegers(delegate.states.count, 2);
    CWAssertEqualObjects(monitor.state.ssid, @"Other");
}

static void testStateCarriesSecurityType(void) {
    FakeWiFiProbe *probe = connectedProbe();
    probe.security = CWWiFiSecurityOpen;
    CWWiFiMonitor *monitor = [[CWWiFiMonitor alloc] initWithProbe:probe];
    [monitor checkNow];
    CWAssertEqualIntegers(monitor.state.security, CWWiFiSecurityOpen);
    CWAssertEqualIntegers(monitor.security, CWWiFiSecurityOpen);
}

static void testSecurityChangeNotifiesDelegate(void) {
    FakeWiFiProbe *probe = connectedProbe();
    probe.security = CWWiFiSecurityWPA2;
    CWWiFiMonitor *monitor = [[CWWiFiMonitor alloc] initWithProbe:probe];
    StateCapturingDelegate *delegate = [StateCapturingDelegate new];
    monitor.delegate = delegate;

    [monitor checkNow];
    probe.security = CWWiFiSecurityOpen;
    [monitor checkNow];
    CWAssertEqualIntegers(delegate.states.count, 2);
    CWAssertEqualIntegers(monitor.state.security, CWWiFiSecurityOpen);
}

void CWRunWiFiMonitorTests(void) {
    testReportsConnectedState();
    testClearsSSIDWhenPowerTurnsOff();
    testNoInterfaceIsUnavailable();
    testReadFailureIsUnavailable();
    testNotifiesOnlyWhenStateChanges();
    testStateCarriesSecurityType();
    testSecurityChangeNotifiesDelegate();
}
