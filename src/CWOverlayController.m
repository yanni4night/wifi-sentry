#import "CWOverlayController.h"

#import <AppKit/AppKit.h>

#import "CWBannerView.h"

static NSPanel *CWCreateOverlayPanel(NSRect frame) {
    NSPanel *panel = [[NSPanel alloc] initWithContentRect:frame
                                                styleMask:(NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel)
                                                  backing:NSBackingStoreBuffered
                                                    defer:NO];
    panel.level = NSStatusWindowLevel;
    panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces
        | NSWindowCollectionBehaviorFullScreenAuxiliary
        | NSWindowCollectionBehaviorStationary
        | NSWindowCollectionBehaviorIgnoresCycle;
    panel.opaque = NO;
    panel.backgroundColor = NSColor.clearColor;
    panel.hasShadow = NO;
    panel.hidesOnDeactivate = NO;
    panel.ignoresMouseEvents = YES;
    panel.releasedWhenClosed = NO;
    panel.excludedFromWindowsMenu = YES;
    panel.animationBehavior = NSWindowAnimationBehaviorNone;
    return panel;
}

@interface CWOverlayController ()
@property (nonatomic, readwrite) BOOL isShowingWarning;
@end

@implementation CWOverlayController {
    NSMutableArray<NSPanel *> *_panels;
    NSString *_lastRefreshKey;
    NSString *_lastSSID;
    NSString *_lastMessage;
    CWOverlayMode _lastMode;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _panels = [NSMutableArray array];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(screenParametersDidChange:)
                                                     name:NSApplicationDidChangeScreenParametersNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)updateWithState:(CWWiFiState *)state
               networks:(NSArray<NSString *> *)networks
                   mode:(CWOverlayMode)mode
                message:(NSString *)message {
    if (!CWShouldShowWarning(state, networks)) {
        [self hideAll];
        return;
    }

    NSString *ssid = state.ssid ?: @"";
    NSString *displayMessage = CWDisplayMessage(message);
    NSString *refreshKey = [NSString stringWithFormat:@"%ld|%@|%@", (long)mode, ssid, displayMessage];
    if (_panels.count > 0 && [refreshKey isEqualToString:_lastRefreshKey]) {
        return;
    }

    _lastRefreshKey = refreshKey;
    _lastSSID = ssid;
    _lastMessage = displayMessage;
    _lastMode = mode;
    [self rebuildPanels];
}

- (void)hideAll {
    [self removeAllPanels];
    self.isShowingWarning = NO;
    _lastRefreshKey = nil;
    _lastSSID = nil;
    _lastMessage = nil;
}

#pragma mark - Panels

- (void)rebuildPanels {
    [self removeAllPanels];

    if (_lastMode == CWOverlayModeBanner) {
        for (NSScreen *screen in NSScreen.screens) {
            NSPanel *panel = [self bannerPanelForScreen:screen];
            if (panel == nil) {
                continue;
            }
            [_panels addObject:panel];
            [panel orderFrontRegardless];
        }
    }
    // card / border 两种样式由后续任务加入。

    self.isShowingWarning = _panels.count > 0;
}

- (NSPanel *)bannerPanelForScreen:(NSScreen *)screen {
    NSRect visibleFrame = screen.visibleFrame;
    CGFloat width = NSWidth(visibleFrame);
    if (width <= 0) {
        return nil;
    }

    CWBannerView *banner = [[CWBannerView alloc] initWithSSID:_lastSSID ?: @""
                                                      message:_lastMessage ?: @""];
    CGFloat height = [banner fittingHeightForWidth:width];
    NSRect frame = NSMakeRect(NSMinX(visibleFrame), NSMaxY(visibleFrame) - height, width, height);

    NSPanel *panel = CWCreateOverlayPanel(frame);
    NSView *container = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, width, height)];
    [container addSubview:banner];
    [NSLayoutConstraint activateConstraints:@[
        [banner.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [banner.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [banner.topAnchor constraintEqualToAnchor:container.topAnchor],
        [banner.bottomAnchor constraintEqualToAnchor:container.bottomAnchor],
    ]];
    panel.contentView = container;
    return panel;
}

- (void)removeAllPanels {
    for (NSPanel *panel in _panels) {
        [panel orderOut:nil];
    }
    [_panels removeAllObjects];
}

- (void)screenParametersDidChange:(NSNotification *)notification {
    if (!self.isShowingWarning || _lastRefreshKey == nil) {
        return;
    }
    [self rebuildPanels];
}

@end
