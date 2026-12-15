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
