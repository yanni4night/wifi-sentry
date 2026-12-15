# CorpWiFiWarn 实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 构建一个常驻 macOS 菜单栏的应用：检测当前连接的 Wi‑Fi，命中用户维护的名单时，在屏幕上持续显示三种可选样式的醒目网络安全警告。

**Architecture:** 原生 AppKit（Objective‑C）单进程菜单栏应用。纯逻辑（输出解析、匹配、文案校验、配置读写）与系统/UI 部分（Wi‑Fi 探测、覆盖层、设置窗口、状态栏、登录项）分层，纯逻辑用自建测试运行器覆盖。CoreWLAN 只负责接口与电源状态，SSID 经 `/usr/sbin/networksetup` 读取，不申请定位权限。应用不发起任何网络连接。

**Tech Stack:** Objective‑C、AppKit、CoreWLAN、ServiceManagement、clang、GNU make、自建 Objective‑C 测试运行器（不依赖 XCTest/Xcode）。

**Spec:** `docs/superpowers/specs/2026-12-15-corp-wifi-warn-design.md`

## Global Constraints

- 平台：macOS 13 及以上；目标机 macOS 14.8.9（x86_64）。
- 仅使用系统框架；无第三方依赖；无网络依赖。
- Objective‑C + AppKit，`clang` 构建；不使用 Swift、Storyboard 或 XIB，界面全部代码创建。
- 应用不得发起任何网络连接（禁止 `NSURLSession`、`NSURLConnection`、`NWConnection` 等），不包含更新检查。
- 不申请定位权限；`Info.plist` 不含定位/麦克风/相机等用途说明键。
- 不使用 shell；外部命令仅限 `/usr/sbin/networksetup`，接口名必须匹配 `^[a-z]+[0-9]+$`。
- Wi‑Fi 匹配：精确、区分大小写；名单保留 SSID 首尾空格；空字符串不可添加。
- 警示语：非空（非纯空白）且不超过 120 字符（按 `NSString.length` 计算，UI 与校验一致）。
- 警告窗口：置顶、所有空间/全屏可见、点击穿透、无关闭按钮、每块屏幕各一份；命中时没有关闭或隐藏入口。
- 配置文件：`~/Library/Application Support/CorpWiFiWarn/config.json`，文件 `0600`，目录 `0700`。
- `LSUIElement=true`，无 Dock 图标；菜单栏是唯一常驻入口。
- 界面语言为中文。所有“完成/通过”的声明必须附带实际命令输出或走查证据。

## Review Focus

- **网络切换或断开后旧警告残留**：从受监控网络切到其他网络、断开或 Wi‑Fi 关闭时，警告必须在下一次检测（约 2 秒）内消失，绝不能继续显示旧 SSID。→ Task 3 `testWarningHidesWhenNetworkChangesOrWiFiTurnsOff`；Task 5 `testClearsSSIDWhenPowerTurnsOff`；Task 7 手动走查。
- **SSID 含空格、中文、emoji 或仅大小写不同**：解析不得吞掉首尾空格，匹配必须精确且区分大小写。→ Task 2 `testPreservesSpacesUnicodeAndCaseInSSID`；Task 3 `testMatchingIsExactAndCaseSensitive`。
- **`networksetup` 失败、输出为空或无法识别**：必须进入“无法读取”并在界面可见，绝不能默默当作“未命中/安全”。→ Task 2 `testUnrecognizedOutputIsUnavailable`、`testEmptyOutputIsUnavailable`；Task 5 `testReadFailureIsUnavailable`。
- **警示语空白或超长**：不能让警告变成空白或无法渲染；空白时保留上一个有效值并提示，超长时拒绝输入。→ Task 3 `testMessageValidation`、`testDisplayMessageFallsBack`；Task 6 手动走查。
- **显示警告期间 Wi‑Fi 关闭或接口消失**：警告必须消失，菜单栏进入可见异常态。→ Task 5 `testClearsSSIDWhenPowerTurnsOff`、`testNoInterfaceIsUnavailable`；Task 7 手动走查。

---

### Task 1: 项目骨架、Info.plist 与构建系统

**Files:**
- Create: `Makefile`
- Create: `Info.plist`
- Create: `.gitignore`
- Create: `src/main.m`
- Create: `src/AppDelegate.h`
- Create: `src/AppDelegate.m`

**Interfaces:**
- Consumes: 无。
- Produces: 可运行、可签名的 `dist/CorpWiFiWarn.app`；`AppDelegate`（`NSApplicationDelegate`）；Make 目标 `build`、`run`、`install`、`clean`（`test` 在 Task 2 加入）。

- [ ] **Step 1: 初始化 git 仓库并写 `.gitignore`**

```bash
git init
```

`.gitignore`：

```gitignore
build/
dist/
.DS_Store
```

- [ ] **Step 2: 写 `Info.plist`**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>CorpWiFiWarn</string>
    <key>CFBundleIdentifier</key>
    <string>com.example.CorpWiFiWarn</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>CorpWiFiWarn</string>
    <key>CFBundleDisplayName</key>
    <string>WiFi 警示</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
```

- [ ] **Step 3: 写 `src/main.m`**

```objc
#import <AppKit/AppKit.h>
#import "AppDelegate.h"

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplication *application = [NSApplication sharedApplication];
        [application setActivationPolicy:NSApplicationActivationPolicyAccessory];
        AppDelegate *delegate = [[AppDelegate alloc] init];
        application.delegate = delegate;
        [application run];
        (void)delegate; // NSApplication.delegate 是 weak，需保证运行期间存活
    }
    return 0;
}
```

- [ ] **Step 4: 写最小的菜单栏 `AppDelegate`**

`src/AppDelegate.h`：

```objc
#import <AppKit/AppKit.h>

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end
```

`src/AppDelegate.m`：`applicationDidFinishLaunching:` 中创建 `NSStatusItem`（`NSVariableStatusItemLength`），图标用 SF Symbol `wifi`；菜单仅含“退出 WiFi 警示”，target 为 `NSApp`、action 为 `terminate:`。

```objc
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
```

- [ ] **Step 5: 写 `Makefile`（本任务的子集，`test` 目标在 Task 2 加入）**

```makefile
APP_NAME := CorpWiFiWarn
DIST_DIR := dist
APP_BUNDLE := $(DIST_DIR)/$(APP_NAME).app
CONTENTS_DIR := $(APP_BUNDLE)/Contents
MACOS_DIR := $(CONTENTS_DIR)/MacOS
BINARY := $(MACOS_DIR)/$(APP_NAME)

CC := clang
CFLAGS := -fobjc-arc -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=13.0
FRAMEWORKS := -framework Foundation -framework AppKit -framework CoreWLAN -framework ServiceManagement

APP_SOURCES := $(wildcard src/*.m)

.PHONY: all build run install clean

all: build

build: $(BINARY)

$(BINARY): $(APP_SOURCES) Info.plist
	@mkdir -p "$(MACOS_DIR)"
	$(CC) $(CFLAGS) $(APP_SOURCES) $(FRAMEWORKS) -o "$(BINARY)"
	@cp Info.plist "$(CONTENTS_DIR)/Info.plist"
	@codesign --force --sign - "$(APP_BUNDLE)"

run: build
	open "$(APP_BUNDLE)"

install: build
	rm -rf "/Applications/$(APP_NAME).app"
	cp -R "$(APP_BUNDLE)" "/Applications/"
	open "/Applications/$(APP_NAME).app"

clean:
	rm -rf "$(DIST_DIR)"
```

- [ ] **Step 6: 构建**

Run: `make build`
Expected: 无编译错误或警告；生成 `dist/CorpWiFiWarn.app`，`codesign --force --sign -` 成功。

- [ ] **Step 7: 运行并手动验证**

Run: `make run`
Expected: 无 Dock 图标；菜单栏出现 Wi‑Fi 图标；点击后菜单含“退出 WiFi 警示”；点击后应用退出。

- [ ] **Step 8: 提交**

```bash
git add Makefile Info.plist .gitignore src/main.m src/AppDelegate.h src/AppDelegate.m
git commit -m "chore: bootstrap menu bar app and build system"
```

---

### Task 2: 测试运行器与 Wi‑Fi 输出解析

**Files:**
- Create: `src/CWDecision.h`
- Create: `src/CWDecision.m`
- Create: `tests/CWTestSupport.h`
- Create: `tests/CWTestSupport.m`
- Create: `tests/CWTestSuites.h`
- Create: `tests/CWTestRunner.m`
- Create: `tests/CWTestDecision.m`
- Modify: `Makefile`（新增 `test` 目标）

**Interfaces:**
- Consumes: 无。
- Produces: `CWWiFiState`、`CWParseNetworksetupOutput`，以及测试宏 `CWAssertTrue`、`CWAssertEqualObjects`、`CWAssertEqualIntegers`；后续任务都在 `CWRunDecisionTests()` 中追加测试函数。

- [ ] **Step 1: 写测试支持与运行器**

`tests/CWTestSupport.h`：

```objc
#import <Foundation/Foundation.h>

void CWAssertTrueAtLine(BOOL condition, NSString *expression, NSInteger line);
void CWAssertEqualObjectsAtLine(id actual, id expected, NSInteger line);
void CWAssertEqualIntegersAtLine(NSInteger actual, NSInteger expected, NSInteger line);
NSInteger CWTestFailureCount(void);

#define CWAssertTrue(expr) CWAssertTrueAtLine((expr), @#expr, __LINE__)
#define CWAssertEqualObjects(actual, expected) CWAssertEqualObjectsAtLine((actual), (expected), __LINE__)
#define CWAssertEqualIntegers(actual, expected) CWAssertEqualIntegersAtLine((actual), (expected), __LINE__)
```

`tests/CWTestSupport.m`：`#include <stdio.h>`；静态计数器 `gFailures`；失败时向 stderr 打印 `FAIL (line N): ...`；`CWAssertEqualObjects` 用 `(actual == expected) || [actual isEqual:expected]`；`CWAssertEqualIntegers` 打印期望值与实际值。

`tests/CWTestSuites.h`：

```objc
void CWRunDecisionTests(void);
```

`tests/CWTestRunner.m`：

```objc
#include <stdio.h>
#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWTestSuites.h"

int main(void) {
    @autoreleasepool {
        CWRunDecisionTests();
        NSInteger failures = CWTestFailureCount();
        if (failures == 0) {
            printf("ALL TESTS PASSED\n");
            return 0;
        }
        fprintf(stderr, "%ld TEST(S) FAILED\n", (long)failures);
        return 1;
    }
}
```

- [ ] **Step 2: 写失败的解析测试**

`tests/CWTestDecision.m`：

```objc
#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWDecision.h"

static void testParsesConnectedOutput(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"Current Wi-Fi Network: Studio-WiFi\n");
    CWAssertEqualIntegers(state.kind, CWWiFiStateKindConnected);
    CWAssertEqualObjects(state.ssid, @"Studio-WiFi");
}

static void testPreservesSpacesUnicodeAndCaseInSSID(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"Current Wi-Fi Network:  公司 Wi-Fi 🏢 \n");
    CWAssertEqualObjects(state.ssid, @" 公司 Wi-Fi 🏢 ");
}

static void testParsesLegacyAirPortPrefix(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"Current AirPort Network: Old\n");
    CWAssertEqualObjects(state.ssid, @"Old");
}

static void testEmptySSIDStaysConnected(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"Current Wi-Fi Network: \n");
    CWAssertEqualIntegers(state.kind, CWWiFiStateKindConnected);
    CWAssertEqualObjects(state.ssid, @"");
}

static void testParsesNotAssociated(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"You are not associated with an AirPort network.\n");
    CWAssertEqualIntegers(state.kind, CWWiFiStateKindNotConnected);
    CWAssertTrue(state.ssid == nil);
}

static void testUnrecognizedOutputIsUnavailable(void) {
    CWWiFiState *state = CWParseNetworksetupOutput(@"networksetup: command failed\n");
    CWAssertEqualIntegers(state.kind, CWWiFiStateKindUnavailable);
    CWAssertEqualObjects(state.detail, @"networksetup: command failed");
}

static void testEmptyOutputIsUnavailable(void) {
    CWAssertEqualIntegers(CWParseNetworksetupOutput(@"").kind, CWWiFiStateKindUnavailable);
    CWAssertEqualIntegers(CWParseNetworksetupOutput(nil).kind, CWWiFiStateKindUnavailable);
}

void CWRunDecisionTests(void) {
    testParsesConnectedOutput();
    testPreservesSpacesUnicodeAndCaseInSSID();
    testParsesLegacyAirPortPrefix();
    testEmptySSIDStaysConnected();
    testParsesNotAssociated();
    testUnrecognizedOutputIsUnavailable();
    testEmptyOutputIsUnavailable();
}
```

- [ ] **Step 3: 给 `Makefile` 加 `test` 目标**

```makefile
BUILD_DIR := build

TEST_SOURCES := $(wildcard tests/*.m) src/CWDecision.m

test:
	@mkdir -p "$(BUILD_DIR)"
	$(CC) $(CFLAGS) -Isrc $(TEST_SOURCES) $(FRAMEWORKS) -o "$(BUILD_DIR)/tests"
	"$(BUILD_DIR)/tests"
```

并把 `test` 加入 `.PHONY`，同时把 `clean` 改为 `rm -rf "$(BUILD_DIR)" "$(DIST_DIR)"`。`TEST_SOURCES` 在 Task 4、5 各追加一个逻辑源文件。

- [ ] **Step 4: 运行测试确认失败**

Run: `make test`
Expected: 编译失败，提示 `CWDecision.h` 不存在或 `CWWiFiState` / `CWParseNetworksetupOutput` 未声明（红）。

- [ ] **Step 5: 写 `src/CWDecision.h` 的解析部分**

```objc
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, CWWiFiStateKind) {
    CWWiFiStateKindWiFiOff = 0,
    CWWiFiStateKindNotConnected,
    CWWiFiStateKindConnected,
    CWWiFiStateKindUnavailable,
};

@interface CWWiFiState : NSObject
@property (nonatomic, readonly) CWWiFiStateKind kind;
@property (nonatomic, copy, readonly, nullable) NSString *ssid;
@property (nonatomic, copy, readonly) NSString *detail;
+ (instancetype)stateWithKind:(CWWiFiStateKind)kind
                        ssid:(nullable NSString *)ssid
                      detail:(NSString *)detail;
- (BOOL)isEqualToState:(CWWiFiState *)other;
@end

CWWiFiState *CWParseNetworksetupOutput(NSString * _Nullable output);

NS_ASSUME_NONNULL_END
```

- [ ] **Step 6: 实现 `CWWiFiState` 与 `CWParseNetworksetupOutput`**

实现规则（`src/CWDecision.m`）：

1. `output` 为 `nil` 时按 `@""` 处理；按 `\n` 分行，每行去掉行尾 `\r`。
2. 任一行以 `Current Wi-Fi Network: ` 或 `Current AirPort Network: ` 开头 → `Connected`，`ssid` 为前缀之后的完整内容（不 trim，保留首尾空格）；`detail` 在 `ssid.length > 0` 时为 `已连接`，否则为 `已连接，但网络名称为空（可能是隐藏网络）`。
3. 否则，若整个输出（不区分大小写）包含 `not associated` 或 `not connected` → `NotConnected`，`ssid = nil`，`detail = 未连接到 Wi-Fi 网络`。
4. 否则 → `Unavailable`，`ssid = nil`，`detail` 为第一个非空行去掉首尾空白并截断到 200 字符；没有非空行时为 `无法读取 Wi-Fi 名称`。
5. `isEqualToState:` 比较 `kind`、`ssid`（nil 安全）与 `detail`。

- [ ] **Step 7: 运行测试确认通过**

Run: `make test`
Expected: `ALL TESTS PASSED`。

- [ ] **Step 8: 提交**

```bash
git add Makefile src/CWDecision.h src/CWDecision.m tests/
git commit -m "feat: add test runner and networksetup output parsing"
```

---

### Task 3: 匹配、名单编辑、警示语文案与模式映射

**Files:**
- Modify: `src/CWDecision.h`
- Modify: `src/CWDecision.m`
- Modify: `tests/CWTestDecision.m`

**Interfaces:**
- Consumes: `CWWiFiState`、`CWParseNetworksetupOutput`（Task 2）。
- Produces（Task 4、5、6、7 依赖）：

```objc
typedef NS_ENUM(NSInteger, CWOverlayMode) {
    CWOverlayModeBanner = 0,
    CWOverlayModeCard,
    CWOverlayModeBorder,
};

extern NSString * const CWDefaultWarningMessage;
extern const NSUInteger CWMaxMessageLength; // 120

BOOL CWIsNetworkMatched(NSString * _Nullable ssid, NSArray<NSString *> *networks);
BOOL CWShouldShowWarning(CWWiFiState *state, NSArray<NSString *> *networks);
NSArray<NSString *> *CWNetworksByAddingNetwork(NSArray<NSString *> *networks, NSString *network);
NSArray<NSString *> *CWNetworksByRemovingNetworkAtIndex(NSArray<NSString *> *networks, NSUInteger index);
BOOL CWIsValidMessage(NSString *message);
NSString *CWDisplayMessage(NSString *message);
NSString *CWOverlayModeToString(CWOverlayMode mode);
BOOL CWOverlayModeFromString(NSString *string, CWOverlayMode *outMode);
```

`CWDefaultWarningMessage` 的值（与 spec 一致，逐字）：

```objc
NSString * const CWDefaultWarningMessage = @"当前网络需要特别注意安全：请勿登录个人账号、传输敏感资料或进行敏感操作。";
```

- [ ] **Step 1: 追加失败测试**

在 `tests/CWTestDecision.m` 中加入：

```objc
static CWWiFiState *connectedState(NSString *ssid) {
    return [CWWiFiState stateWithKind:CWWiFiStateKindConnected ssid:ssid detail:@"已连接"];
}

static CWWiFiState *wifiOffState(void) {
    return [CWWiFiState stateWithKind:CWWiFiStateKindWiFiOff ssid:nil detail:@"Wi-Fi 已关闭"];
}

static void testMatchingIsExactAndCaseSensitive(void) {
    NSArray *networks = @[@"Corp-WiFi"];
    CWAssertTrue(CWIsNetworkMatched(@"Corp-WiFi", networks));
    CWAssertTrue(!CWIsNetworkMatched(@"corp-wifi", networks));
    CWAssertTrue(!CWIsNetworkMatched(@"Corp-WiFi ", networks));
    CWAssertTrue(!CWIsNetworkMatched(@" Corp-WiFi", networks));
    CWAssertTrue(!CWIsNetworkMatched(nil, networks));
}

static void testEmptyNetworkListNeverMatches(void) {
    CWAssertTrue(!CWIsNetworkMatched(@"Corp-WiFi", @[]));
    CWAssertTrue(!CWShouldShowWarning(connectedState(@"Corp-WiFi"), @[]));
}

static void testWarningHidesWhenNetworkChangesOrWiFiTurnsOff(void) {
    NSArray *networks = @[@"Corp-WiFi"];
    CWAssertTrue(CWShouldShowWarning(connectedState(@"Corp-WiFi"), networks));
    CWAssertTrue(!CWShouldShowWarning(connectedState(@"Home"), networks));
    CWAssertTrue(!CWShouldShowWarning(wifiOffState(), networks));
    CWAssertTrue(!CWShouldShowWarning([CWWiFiState stateWithKind:CWWiFiStateKindNotConnected ssid:nil detail:@"未连接"], networks));
    CWAssertTrue(!CWShouldShowWarning([CWWiFiState stateWithKind:CWWiFiStateKindUnavailable ssid:nil detail:@"无法读取"], networks));
}

static void testAddingNetworksRejectsEmptyAndDeduplicates(void) {
    NSArray *networks = CWNetworksByAddingNetwork(@[], @"");
    CWAssertEqualIntegers(networks.count, 0);

    networks = CWNetworksByAddingNetwork(@[], @"Corp-WiFi");
    networks = CWNetworksByAddingNetwork(networks, @"Corp-WiFi");
    CWAssertEqualIntegers(networks.count, 1);

    networks = CWNetworksByAddingNetwork(networks, @"Corp-WiFi ");
    CWAssertEqualIntegers(networks.count, 2);
    CWAssertEqualObjects(networks[1], @"Corp-WiFi ");
}

static void testRemovingNetworkByIndex(void) {
    NSArray *networks = @[@"A", @"B", @"C"];
    CWAssertEqualObjects(CWNetworksByRemovingNetworkAtIndex(networks, 1), (@[@"A", @"C"]));
    CWAssertEqualObjects(CWNetworksByRemovingNetworkAtIndex(networks, 99), networks);
}

static void testMessageValidation(void) {
    CWAssertTrue(!CWIsValidMessage(@""));
    CWAssertTrue(!CWIsValidMessage(@"   \n\t"));
    CWAssertTrue(CWIsValidMessage(@"注意网络安全"));

    NSString *tooLong = [@"" stringByPaddingToLength:CWMaxMessageLength + 1 withString:@"a" startingAtIndex:0];
    CWAssertTrue(!CWIsValidMessage(tooLong));
    CWAssertTrue(CWIsValidMessage([tooLong substringToIndex:CWMaxMessageLength]));
}

static void testDisplayMessageFallsBack(void) {
    CWAssertEqualObjects(CWDisplayMessage(@"  "), CWDefaultWarningMessage);
    CWAssertEqualObjects(CWDisplayMessage(@"自定义"), @"自定义");
}

static void testModeStringRoundTrip(void) {
    CWOverlayMode parsed = CWOverlayModeCard;
    CWAssertTrue(CWOverlayModeFromString(CWOverlayModeToString(CWOverlayModeBanner), &parsed));
    CWAssertEqualIntegers(parsed, CWOverlayModeBanner);
    CWAssertTrue(CWOverlayModeFromString(@"card", &parsed));
    CWAssertEqualIntegers(parsed, CWOverlayModeCard);
    CWAssertTrue(CWOverlayModeFromString(@"border", &parsed));
    CWAssertEqualIntegers(parsed, CWOverlayModeBorder);
    CWAssertTrue(!CWOverlayModeFromString(@"unknown", &parsed));
    CWAssertEqualIntegers(parsed, CWOverlayModeBorder); // 失败时不写 out 参数
}
```

并在 `CWRunDecisionTests()` 末尾调用这些新测试函数。

- [ ] **Step 2: 运行测试确认失败**

Run: `make test`
Expected: 编译失败，新符号未声明（红）。

- [ ] **Step 3: 在 `CWDecision.h/.m` 中实现上述函数**

规则：
- `CWIsNetworkMatched`：`ssid != nil && [networks containsObject:ssid]`。
- `CWShouldShowWarning`：`state.kind == CWWiFiStateKindConnected && CWIsNetworkMatched(state.ssid, networks)`。
- `CWNetworksByAddingNetwork`：`network.length == 0` 或已包含完全相同的字符串时返回原数组；否则返回追加后的新数组。不 trim。
- `CWNetworksByRemovingNetworkAtIndex`：下标越界返回原数组；否则返回删除后的新数组。
- `CWIsValidMessage`：`message != nil`、去首尾空白后非空、`message.length <= CWMaxMessageLength`。
- `CWDisplayMessage`：合法则原样返回，否则返回 `CWDefaultWarningMessage`。
- `CWOverlayModeToString`：`banner` / `card` / `border`。
- `CWOverlayModeFromString`：匹配时写入 `outMode` 并返回 `YES`；否则不写并返回 `NO`。

- [ ] **Step 4: 运行测试确认通过**

Run: `make test`
Expected: `ALL TESTS PASSED`。

- [ ] **Step 5: 提交**

```bash
git add src/CWDecision.h src/CWDecision.m tests/CWTestDecision.m
git commit -m "feat: add SSID matching, network list editing and message validation"
```

---

### Task 4: 配置存储（原子写入、权限、损坏备份）

**Files:**
- Create: `src/CWConfigStore.h`
- Create: `src/CWConfigStore.m`
- Create: `tests/CWTestConfigStore.m`
- Modify: `tests/CWTestSuites.h`
- Modify: `tests/CWTestRunner.m`
- Modify: `Makefile`（`TEST_SOURCES` 追加 `src/CWConfigStore.m`）

**Interfaces:**
- Consumes: `CWOverlayMode`、`CWDefaultWarningMessage`、`CWIsValidMessage`、`CWOverlayModeFromString`、`CWOverlayModeToString`（Task 3）。
- Produces（Task 5、6、11 依赖）：

```objc
@interface CWConfig : NSObject
@property (nonatomic, copy) NSArray<NSString *> *networks;
@property (nonatomic) CWOverlayMode mode;
@property (nonatomic, copy) NSString *message;
+ (instancetype)defaultConfig;
@end

@interface CWConfigStore : NSObject
- (instancetype)initWithDirectoryURL:(NSURL *)directoryURL;
@property (nonatomic, readonly) NSURL *configFileURL;
@property (nonatomic, readonly, copy) NSString *lastLoadWarning; // @"" 表示无警告
- (CWConfig *)loadConfig;
- (BOOL)saveConfig:(CWConfig *)config error:(NSError * _Nullable * _Nullable)error;
@end
```

- [ ] **Step 1: 追加失败测试**

`tests/CWTestConfigStore.m`：

```objc
#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWConfigStore.h"

static NSURL *makeTempDirectory(void) {
    NSString *name = [NSString stringWithFormat:@"corp-wifi-warn-%@", NSUUID.UUID.UUIDString];
    NSURL *url = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
    [[NSFileManager defaultManager] createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:NULL];
    return url;
}

static void testMissingConfigReturnsDefaults(void) {
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:makeTempDirectory()];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.networks.count, 0);
    CWAssertEqualIntegers(config.mode, CWOverlayModeBanner);
    CWAssertEqualObjects(config.message, CWDefaultWarningMessage);
    CWAssertEqualObjects(store.lastLoadWarning, @"");
}

static void testRoundTripAndPermissions(void) {
    NSURL *directory = makeTempDirectory();
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];

    CWConfig *config = [CWConfig defaultConfig];
    config.networks = @[@"Corp-WiFi", @"Home"];
    config.mode = CWOverlayModeBorder;
    config.message = @"自定义警示";

    NSError *error = nil;
    CWAssertTrue([store saveConfig:config error:&error]);

    CWConfig *loaded = [store loadConfig];
    CWAssertEqualObjects(loaded.networks, (@[@"Corp-WiFi", @"Home"]));
    CWAssertEqualIntegers(loaded.mode, CWOverlayModeBorder);
    CWAssertEqualObjects(loaded.message, @"自定义警示");

    NSDictionary *fileAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:store.configFileURL.path error:NULL];
    CWAssertEqualIntegers((NSInteger)[fileAttributes[NSFilePosixPermissions] unsignedLongValue], 0600);

    NSDictionary *directoryAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:directory.path error:NULL];
    CWAssertEqualIntegers((NSInteger)[directoryAttributes[NSFilePosixPermissions] unsignedLongValue], 0700);
}

static void testCorruptJSONIsBackedUp(void) {
    NSURL *directory = makeTempDirectory();
    NSURL *file = [directory URLByAppendingPathComponent:@"config.json"];
    [[@"{not json" dataUsingEncoding:NSUTF8StringEncoding] writeToURL:file atomically:YES];

    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.networks.count, 0);
    CWAssertTrue(store.lastLoadWarning.length > 0);

    NSString *backupName = nil;
    for (NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:directory.path error:NULL]) {
        if ([name hasPrefix:@"config.json.corrupt-"]) backupName = name;
    }
    CWAssertTrue(backupName != nil);
    if (backupName != nil) {
        NSString *backupContent = [NSString stringWithContentsOfFile:[directory URLByAppendingPathComponent:backupName].path
                                                           encoding:NSUTF8StringEncoding error:NULL];
        CWAssertEqualObjects(backupContent, @"{not json");
    }
}

static void testWrongNetworksTypeIsCorrupt(void) {
    NSURL *directory = makeTempDirectory();
    NSDictionary *json = @{ @"version": @1, @"networks": @"not-an-array", @"mode": @"banner" };
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:NULL];
    [data writeToURL:[directory URLByAppendingPathComponent:@"config.json"] atomically:YES];

    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.networks.count, 0);
    CWAssertTrue(store.lastLoadWarning.length > 0);
}

static void testUnknownModeAndInvalidMessageAreSanitized(void) {
    NSURL *directory = makeTempDirectory();
    NSDictionary *json = @{ @"version": @1, @"networks": @[@"A"], @"mode": @"bogus", @"message": @"   " };
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:NULL];
    [data writeToURL:[directory URLByAppendingPathComponent:@"config.json"] atomically:YES];

    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualObjects(config.networks, (@[@"A"]));
    CWAssertEqualIntegers(config.mode, CWOverlayModeBanner);
    CWAssertEqualObjects(config.message, CWDefaultWarningMessage);
    CWAssertEqualObjects(store.lastLoadWarning, @""); // 可修复的字段不算文件损坏
}

void CWRunConfigStoreTests(void) {
    testMissingConfigReturnsDefaults();
    testRoundTripAndPermissions();
    testCorruptJSONIsBackedUp();
    testWrongNetworksTypeIsCorrupt();
    testUnknownModeAndInvalidMessageAreSanitized();
}
```

同时在 `tests/CWTestSuites.h` 声明 `void CWRunConfigStoreTests(void);`，在 `tests/CWTestRunner.m` 的 `CWRunDecisionTests();` 之后调用它。

- [ ] **Step 2: 运行测试确认失败**

Run: `make test`
Expected: 编译失败，`CWConfigStore` 未声明（红）。

- [ ] **Step 3: 实现 `CWConfigStore`**

规则：
- `configFileURL = [directoryURL URLByAppendingPathComponent:@"config.json"]`。
- 加载：文件不存在 → 默认配置、`lastLoadWarning = @""`。
- 文件存在：读数据并用 `NSJSONSerialization` 解析；以下情况视为损坏：读取失败、JSON 非法、根不是字典、`networks` 存在但不是“字符串数组”。
- 损坏时：把原文件移动到同目录 `config.json.corrupt-<yyyyMMdd-HHmmss>`（同名已存在时追加 `-2`、`-3`…），设置 `lastLoadWarning = @"配置文件损坏，已备份并恢复默认设置。"`，返回默认配置。备份失败也不得删除原文件，警告中说明。
- 可修复字段：`networks` 缺失 → 空数组；`mode` 非字符串或未知 → `CWOverlayModeBanner`；`message` 非字符串或不合法 → `CWDefaultWarningMessage`。这些情况 `lastLoadWarning` 保持 `@""`。
- 保存：确保目录存在并显式设为 `0700`（即使已存在）；JSON 键为 `version`（1）、`networks`、`mode`（字符串）、`message`；用 `NSDataWritingAtomic` 写入，成功后显式设为 `0600`；任一步失败返回 `NO` 并填充 `NSError`（domain `CWConfigStoreErrorDomain`）。
- 写入使用 UTF‑8，`NSJSONSerialization` 不排序键也可以。

- [ ] **Step 4: 运行测试确认通过**

Run: `make test`
Expected: `ALL TESTS PASSED`。

- [ ] **Step 5: 提交**

```bash
git add src/CWConfigStore.h src/CWConfigStore.m tests/CWTestConfigStore.m tests/CWTestSuites.h tests/CWTestRunner.m
git commit -m "feat: add config store with atomic writes and corrupt-file backup"
```

---

### Task 5: Wi‑Fi 检测器与菜单栏状态

**Files:**
- Create: `src/CWWiFiProbe.h`
- Create: `src/CWWiFiProbe.m`
- Create: `src/CWWiFiMonitor.h`
- Create: `src/CWWiFiMonitor.m`
- Create: `src/CWStatusItemController.h`
- Create: `src/CWStatusItemController.m`
- Create: `tests/CWTestWiFiMonitor.m`
- Modify: `tests/CWTestSuites.h`
- Modify: `tests/CWTestRunner.m`
- Modify: `src/AppDelegate.m`
- Modify: `Makefile`（`TEST_SOURCES` 追加 `src/CWWiFiMonitor.m`）

**Interfaces:**
- Consumes: `CWWiFiState`、`CWParseNetworksetupOutput`（Task 2）。
- Produces（Task 6、7 依赖）：

```objc
// CWWiFiProbe.h
@protocol CWWiFiProbe <NSObject>
- (nullable NSString *)interfaceName;
- (BOOL)isPowerOn;
- (nullable NSString *)readSSIDOutputForInterface:(NSString *)interfaceName;
@end

@interface CWSystemWiFiProbe : NSObject <CWWiFiProbe>
@end

// CWWiFiMonitor.h
@class CWWiFiMonitor;

@protocol CWWiFiMonitorDelegate <NSObject>
- (void)wifiMonitor:(CWWiFiMonitor *)monitor didUpdateState:(CWWiFiState *)state;
@end

@interface CWWiFiMonitor : NSObject
- (instancetype)initWithProbe:(id<CWWiFiProbe>)probe;
@property (nonatomic, weak, nullable) id<CWWiFiMonitorDelegate> delegate;
@property (nonatomic, readonly, nullable) CWWiFiState *state;
@property (nonatomic) NSTimeInterval pollInterval; // 默认 2.0
- (void)start;
- (void)stop;
- (void)checkNow;
@end

// CWStatusItemController.h
@class CWStatusItemController;

@protocol CWStatusItemControllerDelegate <NSObject>
- (void)statusItemQuit:(CWStatusItemController *)controller;
@end

@interface CWStatusItemController : NSObject
- (instancetype)initWithDelegate:(id<CWStatusItemControllerDelegate>)delegate;
- (void)updateWithState:(CWWiFiState *)state isMatched:(BOOL)isMatched isConfigured:(BOOL)isConfigured;
@end
```

- [ ] **Step 1: 写失败的监视器测试**

`tests/CWTestWiFiMonitor.m`：

```objc
#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWWiFiMonitor.h"

@interface FakeWiFiProbe : NSObject <CWWiFiProbe>
@property (nonatomic, copy) NSString *interfaceName;
@property (nonatomic) BOOL powerOn;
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

void CWRunWiFiMonitorTests(void) {
    testReportsConnectedState();
    testClearsSSIDWhenPowerTurnsOff();
    testNoInterfaceIsUnavailable();
    testReadFailureIsUnavailable();
    testNotifiesOnlyWhenStateChanges();
}
```

同时在 `tests/CWTestSuites.h` 声明 `void CWRunWiFiMonitorTests(void);`，在 `tests/CWTestRunner.m` 中调用。

- [ ] **Step 2: 运行测试确认失败**

Run: `make test`
Expected: 编译失败，`CWWiFiMonitor` 未声明（红）。

- [ ] **Step 3: 实现 `CWSystemWiFiProbe`（真实探测）**

规则：
- `interfaceName`：`CWWiFiClient.sharedWiFiClient.interface.interfaceName`；无接口返回 `nil`。
- `isPowerOn`：接口存在且 `interface.powerOn` 为 `YES`。
- `readSSIDOutputForInterface:`：接口名须匹配 `^[a-z]+[0-9]+$`（`NSPredicate` 的 `SELF MATCHES`），否则返回 `nil`；用 `NSTask` 直接执行 `/usr/sbin/networksetup -getairportnetwork <ifname>`，stdout 与 stderr 接同一个 `NSPipe`；先 `readDataToEndOfFile` 再 `waitUntilExit`；启动失败返回 `nil`；解码先 UTF‑8，失败回退 ISO‑8859‑1。

- [ ] **Step 4: 实现 `CWWiFiMonitor`**

规则：
- `checkNow`：取接口名；`nil` → `Unavailable`（detail `未找到 Wi-Fi 接口`）；电源关闭 → `WiFiOff`（detail `Wi-Fi 已关闭`，`ssid = nil`）；读取返回 `nil` → `Unavailable`（detail `无法执行 networksetup 读取 Wi-Fi 名称`）；否则用 `CWParseNetworksetupOutput` 得到状态。
- 状态与上一个用 `isEqualToState:` 比较，只有变化（或首次）才回调 delegate；`state` 总是更新为最新值。
- `start` 幂等：立即 `checkNow`，再以 `pollInterval`（默认 2.0，秒）启动重复 `NSTimer`；使用 block API + `__weak self` 避免循环引用；同时监听 `NSWorkspaceDidWakeNotification`（`NSWorkspace.notificationCenter`）触发 `checkNow`。
- `stop`：停计时器、移除唤醒监听。
- 运行中修改 `pollInterval` 需重启计时器。

- [ ] **Step 5: 实现 `CWStatusItemController`**

规则：
- 菜单项顺序：状态行（disabled）、分隔线、“退出 WiFi 警示”。
- 状态行文字：`Connected` → `当前网络：<SSID>`（`isMatched` 时为 `当前命中：<SSID>`，并再加一条 disabled 的 `正在显示网络安全警告`）；`NotConnected` → `未连接 Wi-Fi`；`WiFiOff` → `Wi-Fi 已关闭`；`Unavailable` → `无法读取 Wi-Fi 名称（查看设置）`；`isConfigured == NO` 且已连接时追加 `未配置受监控网络`。
- 图标：命中 → `exclamationmark.triangle.fill` 且红色（template 图标配 `button.contentTintColor`）；无法读取 → `exclamationmark.circle` 橙色；Wi‑Fi 关闭 → `wifi.slash`；其余 → `wifi`。tooltip 给出与状态行相同的完整信息。
- “退出”菜单项 target 为 controller，action 调用 `statusItemQuit:`。

- [ ] **Step 6: 在 `AppDelegate` 中接线**

启动时创建 `[[CWWiFiMonitor alloc] initWithProbe:[CWSystemWiFiProbe new]]`、设置 delegate 并 `start`；创建 `CWStatusItemController`（delegate 为 AppDelegate），在监视器回调中用 `isMatched:NO isConfigured:NO` 更新状态行（配置接入在 Task 6）；实现 `statusItemQuit:` → `[NSApp terminate:nil]`。删除 Task 1 中手写的 `_statusItem` 代码。

- [ ] **Step 7: 运行测试确认通过**

Run: `make test`
Expected: `ALL TESTS PASSED`。

- [ ] **Step 8: 在真实机器上手动验证**

Run: `make run`
Expected: 菜单栏状态行显示当前真实网络（本机应类似 `当前网络：Studio-WiFi`）；关闭 Wi‑Fi 后约 2 秒内显示 `Wi-Fi 已关闭`；重新打开 Wi‑Fi 后恢复显示网络名。若显示“无法读取”，记录 `networksetup -getairportnetwork en0` 的实际输出并修复，不能跳过。

- [ ] **Step 9: 提交**

```bash
git add src/CWWiFiProbe.h src/CWWiFiProbe.m src/CWWiFiMonitor.h src/CWWiFiMonitor.m src/CWStatusItemController.h src/CWStatusItemController.m src/AppDelegate.m tests/
git commit -m "feat: add Wi-Fi monitor and menu bar status"
```

---

### Task 6: 设置窗口、登录项与应用接线

**Files:**
- Create: `src/CWLoginItemManager.h`
- Create: `src/CWLoginItemManager.m`
- Create: `src/CWSettingsWindowController.h`
- Create: `src/CWSettingsWindowController.m`
- Modify: `src/CWStatusItemController.h`
- Modify: `src/CWStatusItemController.m`
- Modify: `src/AppDelegate.m`
- Modify: `Makefile`（`install` 目标已存在）

**Interfaces:**
- Consumes: `CWConfigStore`、`CWConfig`（Task 4）；`CWWiFiMonitor`、`CWStatusItemController`（Task 5）；`CWNetworksByAddingNetwork`、`CWNetworksByRemovingNetworkAtIndex`、`CWIsValidMessage`、`CWMaxMessageLength`、`CWOverlayMode*`（Task 3）。
- Produces（Task 7、10 依赖）：

```objc
// CWLoginItemManager.h
@interface CWLoginItemManager : NSObject
- (BOOL)isEnabled;
- (BOOL)setEnabled:(BOOL)enabled error:(NSError * _Nullable * _Nullable)error;
@end

// CWSettingsWindowController.h
@class CWSettingsWindowController;

@protocol CWSettingsWindowControllerDelegate <NSObject>
- (void)settingsController:(CWSettingsWindowController *)controller didChangeConfig:(CWConfig *)config;
- (void)settingsControllerDidRequestRetry:(CWSettingsWindowController *)controller;
- (void)settingsControllerDidRequestToggleLoginItem:(CWSettingsWindowController *)controller;
@end

@interface CWSettingsWindowController : NSObject
- (instancetype)initWithConfigStore:(CWConfigStore *)configStore
                       loginManager:(CWLoginItemManager *)loginManager;
@property (nonatomic, weak, nullable) id<CWSettingsWindowControllerDelegate> delegate;
- (void)showWindow:(nullable id)sender;
- (void)updateWithState:(CWWiFiState *)state isMatched:(BOOL)isMatched;
- (void)updateLoginItemEnabled:(BOOL)enabled;
@end

// CWStatusItemController 在本任务新增：
@protocol CWStatusItemControllerDelegate <NSObject>
- (void)statusItemOpenSettings:(CWStatusItemController *)controller;
- (void)statusItemToggleLoginItem:(CWStatusItemController *)controller;
- (void)statusItemQuit:(CWStatusItemController *)controller;
@end
- (void)updateLoginItemEnabled:(BOOL)enabled;
```

- [ ] **Step 1: 实现 `CWLoginItemManager`**

规则：使用 `SMAppService.mainAppService`（`@available(macOS 13.0, *)`）；`isEnabled` 为 `status == SMAppServiceStatusEnabled`；`setEnabled:error:` 在状态已是目标值时直接返回 `YES`（避免重复 register/unregister 报错），否则调用 `registerAndReturnError:` / `unregisterAndReturnError:`；系统版本不支持时返回 `NO` 并填充中文 `NSError`（domain `CWLoginItemErrorDomain`）。

- [ ] **Step 2: 扩展 `CWStatusItemController`**

在“退出”之前插入“设置…”与“登录时自动启动”（复选）菜单项；实现 `updateLoginItemEnabled:`；两个新菜单项的 action 调用对应 delegate 方法。

- [ ] **Step 3: 实现 `CWSettingsWindowController` 的窗口与控件**

结构：
- `NSWindow`（`titled | closable | miniaturizable`，初始 560×720，标题 `WiFi 警示设置`，`releasedWhenClosed = NO`，首次显示时居中）。
- 根视图为 `NSScrollView`，文档视图为垂直 `NSStackView`（左右边距 20）。
- 区段 1 `当前状态`：可换行的状态标签；`重试` 按钮（仅在状态为 `Unavailable` 时显示，action 调用 `settingsControllerDidRequestRetry:`）。
- 区段 2 `受监控的 Wi-Fi`：辅助文字 `精确匹配，区分大小写。`；固定高度约 110 的滚动列表（每个 SSID 一行：标签 + `删除` 按钮）；输入框（placeholder `输入 Wi-Fi 名称`，回车触发添加）+ `添加` 按钮；`添加当前网络` 按钮。
- 区段 3 `警告显示`：`NSSegmentedControl`，三段标题 `顶部警示条` / `悬浮警示卡片` / `屏幕描边 + 警示牌`；`警示语` 多行 `NSTextView`（高约 80，含滚动）；字数标签 `N / 120`；红色提示标签（默认隐藏）。
- 区段 4 `启动`：复选 `登录时自动启动`。
- 区段 5：固定说明文字 `WiFi 警示只在本机读取当前 Wi-Fi 名称，不发起任何网络连接，不收集或上传数据。`（`secondaryLabelColor`）。

行为：
- 名单：添加走 `CWNetworksByAddingNetwork`（空字符串或重复时无变化）；删除走 `CWNetworksByRemovingNetworkAtIndex`。
- `添加当前网络` 仅在 `updateWithState:` 收到 `Connected` 且 `ssid.length > 0` 时启用。
- 模式切换即时保存。
- 警示语：`NSTextViewDelegate` 中限制新长度不超过 120（含粘贴）；纯空白时显示红色提示 `警示语不能为空` 且不保存，保留配置中的上一个有效值；合法时保存并隐藏提示；字数标签实时更新。
- 登录项复选：点击只调用 `settingsControllerDidRequestToggleLoginItem:`，不直接改系统状态；显示状态由 `updateLoginItemEnabled:` 设置。
- 所有修改：保存成功后才更新内部配置、刷新界面并回调 `didChangeConfig:`；保存失败弹 `NSAlert` 展示错误并回滚界面到 store 中的配置。
- `updateWithState:isMatched:` 更新状态区：已连接时显示 `当前网络：<SSID>` 与（命中时）`已命中受监控网络，正在显示网络安全警告` / `已监控，未命中受监控网络` /（名单为空时）`未配置受监控网络`；未连接、Wi‑Fi 关闭、无法读取分别显示明确原因；无法读取时显示并启用 `重试`。

- [ ] **Step 4: 在 `AppDelegate` 中完成接线**

规则：
- 启动：检查配置文件是否已存在（`NSFileManager fileExistsAtPath:`）→ 创建 `CWConfigStore`（`~/Library/Application Support/CorpWiFiWarn`）→ `loadConfig` → 若 `lastLoadWarning` 非空，弹 `NSAlert` 展示；创建 `CWLoginItemManager`、`CWSettingsWindowController`、`CWStatusItemController`、`CWWiFiMonitor` 并设置 delegate；启动监视器；同步登录项复选状态。
- 首次启动：配置文件原本不存在，或名单为空时，调用 `[settings showWindow:nil]`。
- `refreshUI`：计算 `matched = CWIsNetworkMatched(state.ssid, config.networks)`，更新状态栏与设置窗口（Task 7 再追加覆盖层更新）。
- 设置回调：`didChangeConfig:` 用新配置替换内存配置并 `refreshUI`；`didRequestRetry:` 调用 `[monitor checkNow]`；`didRequestToggleLoginItem:` 按当前登录项状态取反，调用 `setEnabled:error:`，失败时 `NSAlert` 展示错误，成功或失败后都用真实状态刷新设置窗口和状态栏。
- 状态栏回调：`openSettings:` → `[settings showWindow:nil]` 并激活应用；`toggleLoginItem:` 与上面共用同一逻辑；`quit:` → `[NSApp terminate:nil]`。

- [ ] **Step 5: 构建**

Run: `make build`
Expected: 无错误、无警告。

- [ ] **Step 6: 手动验证设置与配置持久化**

Run: `make run`

逐项确认：
1. 首次运行自动打开设置窗口；状态区显示当前网络或明确异常。
2. 点击 `添加当前网络` → 名单出现当前 SSID；菜单栏状态变为 `当前命中：…`。
3. 手动添加一个名称；重复添加同一名称不产生重复行；添加仅大小写不同的名称会新增一行。
4. 删除一行 → 列表和菜单栏状态同步更新。
5. 切换模式后退出再启动 → 选择保持。
6. 编辑警示语 → 字数更新；清空 → 红色提示出现，退出重启后仍是上一个有效文案；输入超过 120 字被拒绝。
7. 关闭设置窗口后应用仍在菜单栏，可从“设置…”重新打开。
8. 用 `killall CorpWiFiWarn` 退出后，把 `config.json` 改成非法 JSON，再 `make run` → 出现损坏提示，`~/Library/Application Support/CorpWiFiWarn/` 下出现 `config.json.corrupt-*`。
9. `make install` 安装到 `/Applications`，勾选 `登录时自动启动`；若系统报错，记录 `NSAlert` 中的实际错误文本，并确认复选状态回弹。

- [ ] **Step 7: 提交**

```bash
git add src/CWLoginItemManager.h src/CWLoginItemManager.m src/CWSettingsWindowController.h src/CWSettingsWindowController.m src/CWStatusItemController.h src/CWStatusItemController.m src/AppDelegate.m
git commit -m "feat: add settings window, login item and app wiring"
```

---

### Task 7: 覆盖层控制器与顶部警示条

**Files:**
- Create: `src/CWOverlayController.h`
- Create: `src/CWOverlayController.m`
- Create: `src/CWBannerView.h`
- Create: `src/CWBannerView.m`
- Modify: `src/AppDelegate.m`

**Interfaces:**
- Consumes: `CWWiFiState`、`CWShouldShowWarning`、`CWDisplayMessage`、`CWOverlayMode`（Task 2/3）；`CWConfig`（Task 4）。
- Produces（Task 8、9 依赖）：

```objc
@interface CWOverlayController : NSObject
- (void)updateWithState:(CWWiFiState *)state
               networks:(NSArray<NSString *> *)networks
                   mode:(CWOverlayMode)mode
                message:(NSString *)message;
- (void)hideAll;
@property (nonatomic, readonly) BOOL isShowingWarning;
@end

@interface CWBannerView : NSView
- (instancetype)initWithSSID:(NSString *)ssid message:(NSString *)message;
- (CGFloat)fittingHeightForWidth:(CGFloat)width;
@end
```

- [ ] **Step 1: 实现覆盖窗口的公共创建函数（`CWOverlayController.m` 内部）**

```objc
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
```

- [ ] **Step 2: 实现 `CWOverlayController`（本任务仅 banner）**

规则：
- `updateWithState:...`：`CWShouldShowWarning` 为假 → `hideAll`。为真时构造刷新键 `mode|ssid|message`；键未变且已有面板 → 直接返回；否则记录输入并重建。
- 重建：先移除所有面板；对 `NSScreen.screens` 每块屏幕，按模式创建面板并 `orderFrontRegardless`（不要 `makeKeyAndOrderFront`）。
- 监听 `NSApplicationDidChangeScreenParametersNotification`：正在显示时按最近一次输入重建。
- `hideAll`：对所有面板 `orderOut:` 并释放引用；`isShowingWarning = NO`。
- banner：窗口 frame 为 `screen.visibleFrame` 顶部整宽，`width = visibleFrame.width`、`height = [view fittingHeightForWidth:width]`、`x = visibleFrame.origin.x`、`y = NSMaxY(visibleFrame) - height`；`panel.contentView = view`。
- 本任务中 card / border 分支不创建面板（由 Task 8、9 实现）。

- [ ] **Step 3: 实现 `CWBannerView`**

结构（具体字号/间距自行决定，但不得偏离）：
- 深红/近黑高对比背景（如 `#4A0E0E`），底部 2pt 高饱和红色描边；白字。
- 横向内容：SF Symbol `exclamationmark.triangle.fill`（红色）→ 粗体标题 `网络安全警告` → SSID 标签 `当前网络：<SSID>` → 警示语正文（`CWDisplayMessage` 已由控制器处理，传入的就是最终文案）。
- 使用 Auto Layout，左右边距 ≥16；最小高度 48；宽度不足时正文换行（最多两行），SSID 优先完整显示；`fittingHeightForWidth:` 通过临时宽度约束 + `fittingSize` 得到高度。
- 纯展示：不添加任何按钮或可交互控件。

- [ ] **Step 4: 在 `AppDelegate.refreshUI` 中接线**

在更新状态栏与设置窗口后调用：

```objc
[_overlay updateWithState:state
                 networks:_config.networks
                     mode:_config.mode
                  message:_config.message];
```

并在 `applicationDidFinishLaunching` 中创建 `_overlay = [[CWOverlayController alloc] init]`。

- [ ] **Step 5: 构建**

Run: `make build`
Expected: 无错误、无警告。

- [ ] **Step 6: 手动验证（banner）**

Run: `make run`，在设置中添加当前网络并选择 `顶部警示条`。

Expected：
1. 每块已连接屏幕顶部立即出现红色警示条，包含标题、当前 SSID 和警示语。
2. 切换 Wi‑Fi 到任一未受监控网络（或关闭 Wi‑Fi）→ 约 2 秒内警示条消失。
3. 重新连接受监控网络 → 约 2 秒内重新出现。
4. 打开一个全屏应用、切换桌面空间 → 警示条仍可见。
5. 在警示条区域点击鼠标 → 事件穿透到下方应用（警示条没有抢走点击）。
6. 修改警示语 → 立即更新；删除名单中的网络 → 立即消失。
7. 多显示器环境重复 1–5；若只有一台显示器，在交付说明中注明多屏未硬件实测。

- [ ] **Step 7: 提交**

```bash
git add src/CWOverlayController.h src/CWOverlayController.m src/CWBannerView.h src/CWBannerView.m src/AppDelegate.m
git commit -m "feat: add overlay controller with top banner warning"
```

---

### Task 8: 悬浮警示卡片

**Files:**
- Create: `src/CWCardView.h`
- Create: `src/CWCardView.m`
- Modify: `src/CWOverlayController.m`

**Interfaces:**
- Consumes: `CWCreateOverlayPanel`、`updateWithState:...`（Task 7）。
- Produces:

```objc
@interface CWCardView : NSView
- (instancetype)initWithSSID:(NSString *)ssid message:(NSString *)message;
- (CGFloat)fittingHeightForWidth:(CGFloat)width;
@end
```

- [ ] **Step 1: 实现 `CWCardView`**

结构：
- 宽度由控制器给定（420，或屏幕可用宽度 − 32 的更小值）；圆角约 14pt；深炭色不透明底；3pt 高饱和红色描边；红色发光/阴影效果（绘制细节自定，见 spec §11，不得裁剪或溢出成锯齿）。
- 垂直排列：红色警告图标 + 粗体标题 `网络安全警告`；`当前网络：<SSID>`；警示语正文（自动换行）。
- 内边距 ≥16；`fittingHeightForWidth:` 同 banner 的测量方式。
- 纯展示，无按钮。

- [ ] **Step 2: 在 `CWOverlayController` 中实现 card 分支**

- 每块屏幕右上角：卡片右边与 `visibleFrame` 右边距 16，顶边与 `visibleFrame` 顶边距 16。
- 窗口 frame 是卡片 rect（若实现发光需要透明边距，则窗口相应外扩，卡片位置仍须满足上述 16pt 规则）。
- `panel.contentView = cardView`。

- [ ] **Step 3: 构建**

Run: `make build`
Expected: 无错误、无警告。

- [ ] **Step 4: 手动验证（card）**

Run: `make run`，在设置中选择 `悬浮警示卡片`。

Expected：卡片立即出现在每块屏幕右上角，包含标题、SSID、警示语；切换网络/关闭 Wi‑Fi 后约 2 秒内消失；全屏应用与切换桌面后仍可见；卡片区域点击穿透；切回 `顶部警示条` 后卡片消失、顶部条出现。

- [ ] **Step 5: 提交**

```bash
git add src/CWCardView.h src/CWCardView.m src/CWOverlayController.m
git commit -m "feat: add floating warning card overlay"
```

---

### Task 9: 屏幕描边 + 警示牌

**Files:**
- Create: `src/CWBorderView.h`
- Create: `src/CWBorderView.m`
- Modify: `src/CWOverlayController.m`

**Interfaces:**
- Consumes: `CWCreateOverlayPanel`、`updateWithState:...`（Task 7）。
- Produces:

```objc
@interface CWBorderView : NSView
- (instancetype)initWithSSID:(NSString *)ssid message:(NSString *)message;
@end
```

- [ ] **Step 1: 实现 `CWBorderView`**

结构：
- 全屏透明视图；沿 `window.screen.visibleFrame` 四边绘制：约 10–12pt 实色红边，向内约 28pt 渐变到透明（例如按 1pt 步进绘制多层描边、透明度递减；具体参数自定）。
- 顶部居中的紧凑警示牌（宽 ≤460，随屏幕可用宽度收缩）：深色底、红色描边或左边条、警告图标、粗体标题 `网络安全警告`、`当前网络：<SSID>`、警示语（最多三行）。
- 警示牌位于 `visibleFrame` 顶部中央、红边内侧，不覆盖菜单栏；使用 Auto Layout。
- 不绘制任何可交互控件；整层点击穿透。

- [ ] **Step 2: 在 `CWOverlayController` 中实现 border 分支**

- 每块屏幕创建一个覆盖整块 `screen.frame` 的面板，`contentView` 为 `CWBorderView`。
- 面板仍使用 `CWCreateOverlayPanel` 的全部属性（置顶、全空间、点击穿透）。

- [ ] **Step 3: 构建**

Run: `make build`
Expected: 无错误、无警告。

- [ ] **Step 4: 手动验证（border）**

Run: `make run`，在设置中选择 `屏幕描边 + 警示牌`。

Expected：每块屏幕四周出现红色描边与光晕，顶部中央出现警示牌；菜单栏与 Dock 不被红边覆盖；切换网络/关闭 Wi‑Fi 后约 2 秒内全部消失；全屏应用、切换桌面、Mission Control 后仍可见；整屏点击穿透（可在红边附近和警示牌上点击验证）；三种模式来回切换无残留窗口。

- [ ] **Step 5: 提交**

```bash
git add src/CWBorderView.h src/CWBorderView.m src/CWOverlayController.m
git commit -m "feat: add screen border overlay with warning sign"
```

---

### Task 10: README、安全审计与最终验收

**Files:**
- Create: `README.md`

**Interfaces:**
- Consumes: 前九个任务的全部产物。
- Produces: 可交付的说明文档与最终验收记录。

- [ ] **Step 1: 写 `README.md`**

必须包含：功能简介（三种警告模式、名单、登录项）；构建与运行（`make build` / `make run` / `make test` / `make install`）；配置与数据位置（`~/Library/Application Support/CorpWiFiWarn/config.json`，权限）；隐私与安全说明（不联网、不申请定位、不读屏幕/键盘、不用 shell；SSID 通过系统 `networksetup` 读取）；已知边界（不做 VPN/防火墙/流量防护；退出应用后警告即消失；登录项依赖系统 `SMAppService` 且建议安装到 `/Applications`）；多显示器验证情况（如适用，注明未硬件实测）。

- [ ] **Step 2: 从干净状态构建并跑全部测试**

```bash
make clean
make build
make test
```

Expected: 构建无警告；`ALL TESTS PASSED`。

- [ ] **Step 3: 安全审计**

```bash
# 运行应用
open dist/CorpWiFiWarn.app
sleep 3
PID=$(pgrep -x CorpWiFiWarn)
echo "pid=$PID"

# 1) 无网络套接字（期望：无输出）
lsof -a -p "$PID" -i

# 2) 源码中无网络 API、无 shell 调用（期望：无匹配）
grep -rnE "NSURLSession|NSURLConnection|CFHTTP|NWConnection|WebSocket|/bin/sh|system\(|popen" src tests || true

# 3) 签名与 Info.plist
codesign -dv dist/CorpWiFiWarn.app
plutil -p dist/CorpWiFiWarn.app/Contents/Info.plist
```

Expected：`lsof` 无网络连接；`grep` 无匹配；签名有效（ad-hoc）；Info.plist 含 `LSUIElement = true`，不含定位/麦克风/相机用途键。首次启动至此时不得出现任何 TCC 权限弹窗（如有，记录并修正）。

- [ ] **Step 4: 最终功能验收（对照 spec §10）**

逐项确认并记录结果：
1. 当前真实网络未加入名单 → 无警告；加入后 → 立即出现。
2. 三种模式切换即时生效、无残留。
3. 修改警示语即时生效；空白被拒绝；超过 120 字被拒绝。
4. 删除命中网络 / 切换到其他网络 / 关闭 Wi‑Fi → 约 2 秒内警告消失。
5. 全屏应用、切换桌面、Mission Control 下警告仍置顶且点击穿透。
6. 多显示器（如有）每屏一份；单屏则注明未硬件实测。
7. 退出并重启应用 → 名单、模式、文案恢复。
8. `make install` 后“登录时自动启动”成功注册（或在文档中记录系统实际错误）。
9. 配置损坏 → 备份 + 提示；无法读取 Wi‑Fi → 菜单栏与设置窗口均可见异常，而不是“安全”。

- [ ] **Step 5: 提交**

```bash
git add README.md
git commit -m "docs: add README and final verification notes"
```
