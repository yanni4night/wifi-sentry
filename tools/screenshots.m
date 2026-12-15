#import <AppKit/AppKit.h>

#import "CWBannerView.h"
#import "CWBorderView.h"
#import "CWCardView.h"
#import "CWDecision.h"

// 文档截图生成器：画面只用固定的虚构 SSID 与演示文案。
// 本工具只链接视图与纯逻辑源码（见 Makefile 的 SCREENSHOT_SOURCES），
// 不链接探测、监视、配置存储或 AppDelegate，因此不可能读到真实网络或配置。

static NSString * const CWScreenshotSSID = @"Studio-WiFi";
static NSString * const CWScreenshotMessageTemplate = @"当前网络 {WIFI_NAME}：这是用于文档演示的提醒文案。";
static NSString * const CWScreenshotOutputDirectory = @"docs/images";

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
        return ok ? EXIT_SUCCESS : EXIT_FAILURE;
    }
}
