#import "AppDelegate.h"

@implementation AppDelegate {
    NSStatusItem *_statusItem;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    _statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    _statusItem.button.image = [NSImage imageWithSystemSymbolName:@"wifi" accessibilityDescription:@"WiFi 警示"];

    NSMenu *menu = [[NSMenu alloc] init];
    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"退出 WiFi 警示"
                                                 action:@selector(terminate:)
                                          keyEquivalent:@"q"];
    quit.target = NSApp;
    [menu addItem:quit];
    _statusItem.menu = menu;
}

@end
