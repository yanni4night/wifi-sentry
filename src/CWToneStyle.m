#import "CWToneStyle.h"

static const CGFloat CWToneSwatchSize = 12;
static const CGFloat CWToneSwatchCornerRadius = 3;

static NSColor *CWColorFromHex(NSUInteger hex) {
    return [NSColor colorWithSRGBRed:(CGFloat)((hex >> 16) & 0xFF) / 255.0
                              green:(CGFloat)((hex >> 8) & 0xFF) / 255.0
                               blue:(CGFloat)(hex & 0xFF) / 255.0
                              alpha:1.0];
}

static CWTone CWClampedTone(CWTone tone) {
    if (tone < CWToneRed || tone > CWToneGraphite) {
        return CWToneRed;
    }
    return tone;
}

@implementation CWToneStyle

+ (NSColor *)accentColorForTone:(CWTone)tone {
    static NSArray<NSColor *> *colors;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // red/orange/amber/blue/purple/green/graphite，与设计文档 §7 的建议色值一致。
        colors = @[
            CWColorFromHex(0xFF453A),
            CWColorFromHex(0xFF9F0A),
            CWColorFromHex(0xFFD60A),
            CWColorFromHex(0x0A84FF),
            CWColorFromHex(0xBF5AF2),
            CWColorFromHex(0x30D158),
            CWColorFromHex(0x8E8E93),
        ];
    });
    return colors[(NSUInteger)CWClampedTone(tone)];
}

+ (NSColor *)backgroundColorForTone:(CWTone)tone {
    static NSArray<NSColor *> *colors;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // 深色底，保证正文白字始终有足够对比度。
        colors = @[
            CWColorFromHex(0x2B0B0B),
            CWColorFromHex(0x2B1606),
            CWColorFromHex(0x2B2306),
            CWColorFromHex(0x06182B),
            CWColorFromHex(0x1E062B),
            CWColorFromHex(0x062B10),
            CWColorFromHex(0x1C1C1E),
        ];
    });
    return colors[(NSUInteger)CWClampedTone(tone)];
}

+ (NSColor *)translucentBackgroundColorForTone:(CWTone)tone {
    return [[self backgroundColorForTone:tone] colorWithAlphaComponent:0.7];
}

+ (NSString *)localizedNameForTone:(CWTone)tone {
    static NSArray<NSString *> *names;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        names = @[@"红", @"橙", @"琥珀", @"蓝", @"紫", @"绿", @"石墨"];
    });
    return names[(NSUInteger)CWClampedTone(tone)];
}

+ (NSImage *)swatchImageForTone:(CWTone)tone {
    // 菜单项图标；只在主线程的 UI 代码里调用，简单的字典缓存即可。
    static NSMutableDictionary<NSNumber *, NSImage *> *images;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        images = [NSMutableDictionary dictionary];
    });

    NSNumber *key = @(CWClampedTone(tone));
    NSImage *image = images[key];
    if (image != nil) {
        return image;
    }

    NSColor *color = [self accentColorForTone:tone];
    image = [NSImage imageWithSize:NSMakeSize(CWToneSwatchSize, CWToneSwatchSize)
                           flipped:NO
                    drawingHandler:^BOOL(NSRect rect) {
        NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect
                                                            xRadius:CWToneSwatchCornerRadius
                                                            yRadius:CWToneSwatchCornerRadius];
        [color setFill];
        [path fill];
        return YES;
    }];
    images[key] = image;
    return image;
}

@end
