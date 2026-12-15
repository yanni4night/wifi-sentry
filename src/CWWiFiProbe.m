#import "CWWiFiProbe.h"

#import <CoreWLAN/CoreWLAN.h>

static NSString *const CWNetworksetupPath = @"/usr/sbin/networksetup";
static NSString *const CWInterfaceNamePattern = @"^[a-z]+[0-9]+$";

@implementation CWSystemWiFiProbe

- (nullable NSString *)interfaceName {
    return CWWiFiClient.sharedWiFiClient.interface.interfaceName;
}

- (BOOL)isPowerOn {
    CWInterface *interface = CWWiFiClient.sharedWiFiClient.interface;
    return interface != nil && interface.powerOn;
}

- (CWWiFiSecurity)security {
    CWInterface *interface = CWWiFiClient.sharedWiFiClient.interface;
    if (interface == nil) {
        return CWWiFiSecurityUnknown;
    }
    switch (interface.security) {
        case kCWSecurityNone:
            return CWWiFiSecurityOpen;
        case kCWSecurityWEP:
        case kCWSecurityDynamicWEP:
            return CWWiFiSecurityWEP;
        case kCWSecurityOWE:
        case kCWSecurityOWETransition:
            return CWWiFiSecurityOWE;
        case kCWSecurityWPAPersonal:
        case kCWSecurityWPAPersonalMixed:
            return CWWiFiSecurityWPA;
        case kCWSecurityWPA2Personal:
        case kCWSecurityPersonal:
            return CWWiFiSecurityWPA2;
        case kCWSecurityWPA3Personal:
        case kCWSecurityWPA3Transition:
            return CWWiFiSecurityWPA3;
        case kCWSecurityWPAEnterprise:
        case kCWSecurityWPAEnterpriseMixed:
        case kCWSecurityWPA2Enterprise:
        case kCWSecurityWPA3Enterprise:
        case kCWSecurityEnterprise:
            return CWWiFiSecurityEnterprise;
        case kCWSecurityUnknown:
            return CWWiFiSecurityUnknown;
    }
    return CWWiFiSecurityUnknown;
}

- (nullable NSString *)readSSIDOutputForInterface:(NSString *)interfaceName {
    if (![self isValidInterfaceName:interfaceName]) {
        return nil;
    }

    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:CWNetworksetupPath];
    task.arguments = @[ @"-getairportnetwork", interfaceName ];

    NSPipe *pipe = [NSPipe pipe];
    task.standardOutput = pipe;
    task.standardError = pipe;

    NSError *launchError = nil;
    if (![task launchAndReturnError:&launchError]) {
        return nil;
    }

    NSData *data = [pipe.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];

    NSString *output = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (output == nil) {
        output = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    }
    return output;
}

- (BOOL)isValidInterfaceName:(NSString *)interfaceName {
    if (interfaceName.length == 0) {
        return NO;
    }
    NSPredicate *predicate = [NSPredicate predicateWithFormat:@"SELF MATCHES %@", CWInterfaceNamePattern];
    return [predicate evaluateWithObject:interfaceName];
}

@end
