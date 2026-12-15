#import "CWOverlayController.h"

#import <AppKit/AppKit.h>

#import "CWBannerView.h"
#import "CWBorderView.h"
#import "CWCardView.h"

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
    NSString *_lastMessage;
    CWTone _lastTone;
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

- (void)updateWithSSID:(NSString *)ssid
               message:(NSString *)message
                  tone:(CWTone)tone
                  mode:(CWOverlayMode)mode {
    if (ssid == nil || message == nil) {
        [self hideAll];
        return;
    }

    // 字段带长度前缀，避免 SSID/文案里的分隔符造成不同组合生成相同 key。
    NSString *refreshKey = [NSString stringWithFormat:@"%ld|%lu:%@|%lu:%@|%ld",
                            (long)mode, (unsigned long)ssid.length, ssid,
                            (unsigned long)message.length, message, (long)tone];
    if (_panels.count > 0 && [refreshKey isEqualToString:_lastRefreshKey]) {
        return;
    }

    _lastRefreshKey = refreshKey;
    _lastMessage = message;
    _lastTone = tone;
    _lastMode = mode;
    [self rebuildPanels];
}

- (void)hideAll {
    [self removeAllPanels];
    self.isShowingWarning = NO;
    _lastRefreshKey = nil;
    _lastMessage = nil;
    _lastTone = CWToneRed;
    _lastMode = (CWOverlayMode)-1;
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
    } else if (_lastMode == CWOverlayModeCard) {
        for (NSScreen *screen in NSScreen.screens) {
            NSPanel *panel = [self cardPanelForScreen:screen];
            if (panel == nil) {
                continue;
            }
            [_panels addObject:panel];
            [panel orderFrontRegardless];
        }
    } else if (_lastMode == CWOverlayModeBorder) {
        for (NSScreen *screen in NSScreen.screens) {
            NSPanel *panel = [self borderPanelForScreen:screen];
            if (panel == nil) {
                continue;
            }
            [_panels addObject:panel];
            [panel orderFrontRegardless];
        }
    }

    self.isShowingWarning = _panels.count > 0;
}

- (NSPanel *)bannerPanelForScreen:(NSScreen *)screen {
    NSRect visibleFrame = screen.visibleFrame;
    CGFloat width = NSWidth(visibleFrame);
    if (width <= 0) {
        return nil;
    }

    CWBannerView *banner = [[CWBannerView alloc] initWithMessage:_lastMessage ?: @""
                                                           tone:_lastTone];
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

- (NSPanel *)cardPanelForScreen:(NSScreen *)screen {
    NSRect visibleFrame = screen.visibleFrame;
    CGFloat availableWidth = NSWidth(visibleFrame) - 32;
    if (availableWidth <= 0) {
        return nil;
    }
    CGFloat cardWidth = MIN(420, availableWidth);

    CWCardView *card = [[CWCardView alloc] initWithMessage:_lastMessage ?: @""
                                                      tone:_lastTone];
    CGFloat cardHeight = [card fittingHeightForWidth:cardWidth];

    // 视图四周有透明发光边距：窗口相应外扩，可见卡片仍距 visibleFrame 顶边/右边 16pt。
    CGFloat margin = CWCardView.glowMargin;
    CGFloat width = cardWidth + 2 * margin;
    CGFloat height = cardHeight + 2 * margin;
    NSRect frame = NSMakeRect(NSMaxX(visibleFrame) - 16 - cardWidth - margin,
                              NSMaxY(visibleFrame) - 16 - cardHeight - margin,
                              width, height);

    NSPanel *panel = CWCreateOverlayPanel(frame);
    card.frame = NSMakeRect(0, 0, width, height);
    card.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    panel.contentView = card;
    return panel;
}

- (NSPanel *)borderPanelForScreen:(NSScreen *)screen {
    NSRect frame = screen.frame;
    if (NSIsEmptyRect(frame)) {
        return nil;
    }

    // 面板覆盖整块屏幕；描边与警示牌由视图沿 visibleFrame 绘制，不压菜单栏/Dock。
    CWBorderView *border = [[CWBorderView alloc] initWithMessage:_lastMessage ?: @""
                                                           tone:_lastTone];
    NSPanel *panel = CWCreateOverlayPanel(frame);
    border.frame = NSMakeRect(0, 0, NSWidth(frame), NSHeight(frame));
    border.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    panel.contentView = border;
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
