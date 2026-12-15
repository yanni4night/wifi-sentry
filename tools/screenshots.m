#import <AppKit/AppKit.h>

#import "CWBannerView.h"
#import "CWBorderView.h"
#import "CWCardView.h"
#import "CWConfigStore.h"
#import "CWDecision.h"
#import "CWLoginItemManager.h"
#import "CWSettingsWindowController.h"

// 文档截图生成器：画面只用固定的虚构 SSID 与演示文案。
// 本工具不链接探测、监视或 AppDelegate；设置窗口截图使用临时目录里的演示配置，
// 因此不可能读到真实的配置文件或 SSID。

static NSString * const CWScreenshotSSID = @"Studio-WiFi";
static NSString * const CWScreenshotMessageTemplate = @"当前网络 {WIFI_NAME}：这是用于文档演示的提醒文案。";
static NSString * const CWScreenshotOutputDirectory = @"docs/images";
static NSString * const CWScreenshotSettingsWindowTitle = @"WiFi 哨兵设置";

static NSString *CWScreenshotMessage(void) {
    return CWRenderMessage(CWScreenshotMessageTemplate, CWScreenshotSSID);
}

static BOOL CWScreenshotWriteView(NSView *view, NSString *fileName) {
    [view layoutSubtreeIfNeeded];
    view.needsDisplay = YES;

    NSRect bounds = view.bounds;
    if (NSIsEmptyRect(bounds)) {
        fprintf(stderr, "截图失败：%s 的尺寸为空\n", fileName.UTF8String);
        return NO;
    }

    NSBitmapImageRep *rep = [view bitmapImageRepForCachingDisplayInRect:bounds];
    if (rep == nil) {
        fprintf(stderr, "截图失败：无法为 %s 创建位图\n", fileName.UTF8String);
        return NO;
    }
    [view cacheDisplayInRect:bounds toBitmapImageRep:rep];

    NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    if (png == nil) {
        fprintf(stderr, "截图失败：无法把 %s 编码为 PNG\n", fileName.UTF8String);
        return NO;
    }

    NSString *path = [CWScreenshotOutputDirectory stringByAppendingPathComponent:fileName];
    if (![png writeToFile:path atomically:YES]) {
        fprintf(stderr, "截图失败：无法写入 %s\n", path.UTF8String);
        return NO;
    }
    printf("已生成 %s（%lux%lu 像素，%lu 字节）\n", path.UTF8String,
           (unsigned long)rep.pixelsWide, (unsigned long)rep.pixelsHigh, (unsigned long)png.length);
    return YES;
}

static BOOL CWScreenshotBanner(CWTone tone, NSString *fileName) {
    const CGFloat width = 1440;
    CWBannerView *banner = [[CWBannerView alloc] initWithMessage:CWScreenshotMessage() tone:tone];
    CGFloat height = [banner fittingHeightForWidth:width];
    banner.frame = NSMakeRect(0, 0, width, height);
    return CWScreenshotWriteView(banner, fileName);
}

static BOOL CWScreenshotCard(CWTone tone, NSString *fileName) {
    const CGFloat width = 420;
    CWCardView *card = [[CWCardView alloc] initWithMessage:CWScreenshotMessage() tone:tone];
    CGFloat height = [card fittingHeightForWidth:width];
    CGFloat glow = [CWCardView glowMargin];
    card.frame = NSMakeRect(0, 0, width + 2 * glow, height + 2 * glow);
    return CWScreenshotWriteView(card, fileName);
}

static BOOL CWScreenshotBorder(CWTone tone, NSString *fileName) {
    NSScreen *screen = [NSScreen mainScreen];
    NSRect frame = screen != nil ? screen.frame : NSMakeRect(0, 0, 1440, 900);

    // 用主屏 frame 大小的离屏窗口，让 CWBorderView 能按 visibleFrame 布局描边与警示牌。
    NSWindow *window = [[NSWindow alloc] initWithContentRect:frame
                                                   styleMask:NSWindowStyleMaskBorderless
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    CWBorderView *borderView = [[CWBorderView alloc] initWithMessage:CWScreenshotMessage() tone:tone];
    window.contentView = borderView;
    [window setFrame:frame display:NO];
    [borderView layoutSubtreeIfNeeded];
    return CWScreenshotWriteView(borderView, fileName);
}

#pragma mark - Settings window

static NSStackView *CWScreenshotSectionWithTitle(NSStackView *rootStack, NSString *title) {
    for (NSView *view in rootStack.arrangedSubviews) {
        if (![view isKindOfClass:[NSStackView class]]) {
            continue;
        }
        NSStackView *section = (NSStackView *)view;
        NSView *firstView = section.arrangedSubviews.firstObject;
        if ([firstView isKindOfClass:[NSTextField class]]
            && [((NSTextField *)firstView).stringValue isEqualToString:title]) {
            return section;
        }
    }
    return nil;
}

static BOOL CWScreenshotScrollToSection(NSScrollView *scrollView, NSStackView *rootStack, NSString *title) {
    NSStackView *section = CWScreenshotSectionWithTitle(rootStack, title);
    if (section == nil) {
        fprintf(stderr, "截图失败：找不到“%s”设置区\n", title.UTF8String);
        return NO;
    }

    NSView *documentView = scrollView.documentView;
    NSClipView *clipView = scrollView.contentView;
    NSRect sectionRect = [section convertRect:section.bounds toView:documentView];
    CGFloat maxOriginY = MAX(NSHeight(documentView.bounds) - NSHeight(clipView.bounds), 0);
    CGFloat originY = MIN(MAX(NSMinY(sectionRect) - 8, 0), maxOriginY);
    [clipView scrollToPoint:NSMakePoint(0, originY)];
    [scrollView reflectScrolledClipView:clipView];
    [documentView layoutSubtreeIfNeeded];
    return YES;
}

static BOOL CWScreenshotSettings(void) {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    // 只使用临时目录中的演示配置；绝不构造或读取真实的配置路径。
    NSURL *temporaryDirectory = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
        URLByAppendingPathComponent:[@"WiFiSentry-Screenshots-" stringByAppendingString:NSUUID.UUID.UUIDString]
                        isDirectory:YES];
    if (![fileManager createDirectoryAtURL:temporaryDirectory
               withIntermediateDirectories:YES
                                attributes:nil
                                     error:NULL]) {
        fprintf(stderr, "截图失败：无法创建临时目录\n");
        return NO;
    }

    BOOL ok = NO;
    do {
        CWConfig *config = [CWConfig defaultConfig];
        CWMessage *firstMessage = [CWMessage messageWithIdentifier:@"demo-message-1"
                                                              text:@"当前网络 {WIFI_NAME}：请勿登录个人账号或传输敏感资料。"];
        CWMessage *secondMessage = [CWMessage messageWithIdentifier:@"demo-message-2"
                                                               text:@"已连接受监控网络 {WIFI_NAME}：请遵守公司网络安全规范。"];
        config.messages = @[firstMessage, secondMessage];
        config.networks = @[
            [CWNetworkEntry entryWithSSID:CWScreenshotSSID messageID:secondMessage.identifier tone:CWTonePurple],
            [CWNetworkEntry entryWithSSID:@"Office-Lab" messageID:firstMessage.identifier tone:CWToneBlue],
        ];
        config.mode = CWOverlayModeBanner;

        CWOpenNetworkRule *openRule = [CWOpenNetworkRule defaultRuleWithMessageID:firstMessage.identifier];
        openRule.enabled = YES;
        openRule.tone = CWToneAmber;
        openRule.treatWEPAsInsecure = YES;
        config.openNetwork = openRule;

        CWConfigStore *configStore = [[CWConfigStore alloc] initWithDirectoryURL:temporaryDirectory];
        NSError *error = nil;
        if (![configStore saveConfig:config error:&error]) {
            fprintf(stderr, "截图失败：无法写入演示配置（%s）\n",
                    error.localizedDescription.UTF8String ?: "未知错误");
            break;
        }

        CWLoginItemManager *loginItemManager = [[CWLoginItemManager alloc] init];
        CWSettingsWindowController *settings =
            [[CWSettingsWindowController alloc] initWithConfigStore:configStore
                                                       loginManager:loginItemManager];
        // 不展示本机真实的登录项状态。
        [settings updateLoginItemStatus:CWLoginItemStatusNotRegistered];
        CWWiFiState *state = [CWWiFiState stateWithKind:CWWiFiStateKindConnected
                                                   ssid:CWScreenshotSSID
                                               security:CWWiFiSecurityWPA2
                                                 detail:@"已连接"];
        [settings updateWithState:state isMatched:YES];

        NSWindow *window = nil;
        for (NSWindow *candidate in NSApp.windows) {
            if ([candidate.title isEqualToString:CWScreenshotSettingsWindowTitle]) {
                window = candidate;
                break;
            }
        }
        if (window == nil) {
            fprintf(stderr, "截图失败：找不到设置窗口\n");
            break;
        }

        [window layoutIfNeeded];
        NSView *contentView = window.contentView;
        [contentView layoutSubtreeIfNeeded];

        NSScrollView *scrollView = nil;
        for (NSView *subview in contentView.subviews) {
            if ([subview isKindOfClass:[NSScrollView class]]) {
                scrollView = (NSScrollView *)subview;
                break;
            }
        }
        NSStackView *rootStack = nil;
        for (NSView *subview in scrollView.documentView.subviews) {
            if ([subview isKindOfClass:[NSStackView class]]) {
                rootStack = (NSStackView *)subview;
                break;
            }
        }
        if (scrollView == nil || rootStack == nil) {
            fprintf(stderr, "截图失败：设置窗口布局不符合预期\n");
            break;
        }

        ok = CWScreenshotScrollToSection(scrollView, rootStack, @"文案")
            && CWScreenshotWriteView(contentView, @"settings-messages.png");
        ok = CWScreenshotScrollToSection(scrollView, rootStack, @"受监控的 Wi-Fi")
            && CWScreenshotWriteView(contentView, @"settings-networks.png") && ok;
    } while (0);

    [fileManager removeItemAtURL:temporaryDirectory error:NULL];
    return ok;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];

        [[NSFileManager defaultManager] createDirectoryAtPath:CWScreenshotOutputDirectory
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:NULL];

        BOOL ok = YES;
        ok = CWScreenshotBanner(CWToneRed, @"banner-red.png") && ok;
        ok = CWScreenshotBanner(CWToneBlue, @"banner-blue.png") && ok;
        ok = CWScreenshotCard(CWToneAmber, @"card-amber.png") && ok;
        ok = CWScreenshotCard(CWTonePurple, @"card-purple.png") && ok;
        ok = CWScreenshotBorder(CWToneGreen, @"border-green.png") && ok;
        ok = CWScreenshotBorder(CWToneGraphite, @"border-graphite.png") && ok;
        ok = CWScreenshotSettings() && ok;
        return ok ? EXIT_SUCCESS : EXIT_FAILURE;
    }
}
