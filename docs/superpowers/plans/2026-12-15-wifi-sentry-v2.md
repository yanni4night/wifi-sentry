# WiFi Sentry v2（可配置文案与色调、更名、开源文档）实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把 WiFi 警示升级为 WiFi Sentry：文案库（含 `{WIFI_NAME}` 占位）+ 每网络文案/色调、项目全面更名、通用二进制、双语用户文档与开发文档，并保持全部安全约束与测试通过。

**Architecture:** 纯逻辑（`CWDecision` 数据模型与规则、`CWConfigStore` 配置 v2/迁移/清洗）与系统/UI 层（设置窗口、覆盖层、菜单栏、探测）继续分层；`CWToneStyle` 集中色调配色，三种覆盖视图共享；`tools/screenshots.m` 离屏渲染文档截图，不读取真实网络。

**Tech Stack:** Objective-C、AppKit、CoreWLAN、ServiceManagement、clang、GNU make、自建 Objective-C 测试运行器。

**Spec:** `docs/superpowers/specs/2026-12-15-wifi-sentry-v2-design.md`

## Global Constraints

- 平台：macOS 13 及以上；目标机 macOS 14.8.9（x86_64，Intel）。
- 仅使用系统框架；无第三方依赖；无网络依赖。
- Objective‑C + AppKit，`clang` 构建；不使用 Swift、Storyboard 或 XIB。
- 应用不得发起任何网络连接（禁止 `NSURLSession`、`NSURLConnection`、`NWConnection` 等），不包含更新检查。
- 不申请定位权限；`Info.plist` 不含定位/麦克风/相机等用途说明键。
- 不使用 shell；外部命令仅限 `/usr/sbin/networksetup`，接口名必须匹配 `^[a-z]+[0-9]+$`。
- Wi‑Fi 匹配：精确、区分大小写；SSID 保留首尾空格。
- 文案：非空（非纯空白）且不超过 200 字符（`NSString.length`）。
- 警示语中的 `{WIFI_NAME}` 必须替换为当前 SSID；未知花括号保持字面；替换只做一遍，不递归。
- 色调：`red`/`orange`/`amber`/`blue`/`purple`/`green`/`graphite` 七种预设；警告正文为高对比白字。
- 配置文件：`~/Library/Application Support/WiFiSentry/config.json`，文件 `0600`，目录 `0700`。
- `LSUIElement=true`，无 Dock 图标；菜单栏是唯一常驻入口。
- 界面中文；`README.md` 中文、`README_EN.md` 英文、`DEVELOP.md` 与 `AGENTS.md` 中文。
- 构建产物默认通用二进制（`x86_64` + `arm64`）；arm64 只能交叉编译验证，无法在本机运行。
- 截图只允许虚构数据（固定 SSID `Studio-WiFi`），不得读取或展示真实网络。
- 所有“完成/通过”的声明必须附带实际命令输出。
- Git 身份已为 `yanni4night <yanni4night>`（作者与提交者均一致）：不重写历史；后续提交沿用该身份。
- 不设置、不推送远端；remote 由用户自行配置。

## Review Focus

- **`{WIFI_NAME}` 未被替换或替换出错**（SSID 含 `{`、`}`、`$`、`\`、中文、emoji，或模板含未知占位符）：警告不能显示原始占位符，也不能递归展开。→ Task 3 测试 `testRendersWiFiNamePlaceholder`。
- **删除或损坏的文案引用让警告变空白**：网络引用的 `messageID` 不存在时必须回退到第一条文案，UI 必须阻止删除使用中的文案。→ Task 3 测试 `testCleansMessagesAndNetworks`；Task 4 手动走查。
- **v1 配置迁移丢网络、丢 mode 或产生重复 SSID**：升级后必须保留全部网络（含首尾空格）、原 `mode`，并写回 v2。→ Task 3 测试 `testMigratesVersion1Config`、`testMigrationWritesBackV2`。
- **色调与白字对比度不足**：每种色调都必须使用足够深的背景，白字可读。→ Task 7 手动走查全部七种色调 × 三种样式。
- **截图泄露真实 SSID/主机信息**：截图工具只能使用虚构数据，绝不读取真实配置或网络。→ Task 8 源码检查（工具只链接视图与纯逻辑，不链接探测/配置）与图片人工检查。

---

### Task 1: 通用二进制构建

**Files:**
- Modify: `Makefile`

**Interfaces:**
- Consumes: 现有 `Makefile`（`APP_NAME`、`CC`、`CFLAGS`、`$(BINARY)` 目标）。
- Produces: `ARCHS` 变量（默认 `x86_64 arm64`）与 `ARCH_FLAGS`，后续任务继续使用；应用目标为 fat binary，测试目标仍为宿主架构。

- [ ] **Step 1: 在 `Makefile` 中加入架构变量**

在 `CFLAGS` 附近加入：

```makefile
ARCHS ?= x86_64 arm64
ARCH_FLAGS := $(foreach arch,$(ARCHS),-arch $(arch))
```

- [ ] **Step 2: 只让应用目标使用 `ARCH_FLAGS`**

```makefile
$(BINARY): $(APP_SOURCES) Info.plist
	@mkdir -p "$(MACOS_DIR)"
	$(CC) $(CFLAGS) $(ARCH_FLAGS) $(APP_SOURCES) $(FRAMEWORKS) -o "$(BINARY)"
	@cp Info.plist "$(CONTENTS_DIR)/Info.plist"
	@codesign --force --sign - "$(APP_BUNDLE)"
```

`test` 目标保持原样（宿主架构，无需交叉编译）。

- [ ] **Step 3: 构建并验证双架构**

Run: `make clean && make build && lipo -info "dist/CorpWiFiWarn.app/Contents/MacOS/CorpWiFiWarn"`
Expected: `Architectures in the fat file: ... are: x86_64 arm64`

- [ ] **Step 4: 运行宿主切片并清理**

Run: `open dist/CorpWiFiWarn.app && sleep 2 && pgrep -x CorpWiFiWarn && killall CorpWiFiWarn`
Expected: 打印进程号后应用退出（Intel 宿主运行 x86_64 切片）。

- [ ] **Step 5: 提交**

```bash
git add Makefile
git commit -m "build: produce a universal x86_64+arm64 binary by default"
```

---

### Task 2: 应用身份更名（代码与构建产物）

**Files:**
- Modify: `Makefile`（`APP_NAME`）
- Modify: `Info.plist`
- Modify: `src/AppDelegate.m:29,128`
- Modify: `src/CWStatusItemController.m:59,154`
- Modify: `src/CWSettingsWindowController.m:84,328`

**Interfaces:**
- Consumes: Task 1 的构建系统。
- Produces: 可执行文件与产物名 `WiFiSentry`、Bundle ID `com.yanni4night.WiFiSentry`、显示名 `WiFi 哨兵`、配置目录 `~/Library/Application Support/WiFiSentry`；分支名 `feature/wifi-sentry`。后续任务与文档统一使用这些名称。

- [ ] **Step 1: 重命名分支**

Run: `git branch -m feature/wifi-sentry`
Expected: `git branch --show-current` 输出 `feature/wifi-sentry`。

- [ ] **Step 2: 更新 `Makefile` 与 `Info.plist`**

`Makefile`：`APP_NAME := WiFiSentry`。

`Info.plist` 中：

```xml
<key>CFBundleExecutable</key><string>WiFiSentry</string>
<key>CFBundleIdentifier</key><string>com.yanni4night.WiFiSentry</string>
<key>CFBundleName</key><string>WiFiSentry</string>
<key>CFBundleDisplayName</key><string>WiFi 哨兵</string>
```

- [ ] **Step 3: 更新代码中的名称**

- `src/AppDelegate.m:29`：配置目录 `@"WiFiSentry"`。
- `src/AppDelegate.m:128`：`…允许 WiFi 哨兵。`
- `src/CWStatusItemController.m:59`：菜单项 `退出 WiFi 哨兵`。
- `src/CWStatusItemController.m:154`：图标辅助说明 `WiFi 哨兵`。
- `src/CWSettingsWindowController.m:84`：窗口标题 `WiFi 哨兵设置`。
- `src/CWSettingsWindowController.m:328`：隐私说明以 `WiFi 哨兵只在本机…` 开头。

- [ ] **Step 4: 构建、测试并验证身份**

Run: `make clean && make build && make test`
Expected: 生成 `dist/WiFiSentry.app`；`ALL TESTS PASSED`。

Run: `plutil -p dist/WiFiSentry.app/Contents/Info.plist | grep -E 'CFBundle(DisplayName|Identifier|Name|Executable)'`
Expected: 显示 `WiFi 哨兵`、`com.yanni4night.WiFiSentry`、`WiFiSentry`、`WiFiSentry`。

Run: `open dist/WiFiSentry.app && sleep 2 && pgrep -x WiFiSentry && killall WiFiSentry`
Expected: 进程名为 `WiFiSentry`。

- [ ] **Step 5: 清理可能新建的配置目录（安全方式）**

Run:

```bash
CONFIG_DIR="$HOME/Library/Application Support/WiFiSentry"
if [ -e "$CONFIG_DIR/config.json" ]; then
  echo "保留已有配置：$CONFIG_DIR/config.json"
else
  rmdir "$CONFIG_DIR" 2>/dev/null || true
fi
```

说明：只在没有配置文件时移除空目录；已有配置一律保留。旧目录 `CorpWiFiWarn` 不迁移（设计 §3 非目标）。

- [ ] **Step 6: 提交**

```bash
git add Makefile Info.plist src/AppDelegate.m src/CWStatusItemController.m src/CWSettingsWindowController.m
git commit -m "refactor: rename the app to WiFi Sentry"
```

---

### Task 3: 数据模型 v2（文案、色调、网络条目、配置迁移与清洗）

**Files:**
- Modify: `src/CWDecision.h`
- Modify: `src/CWDecision.m`
- Modify: `src/CWConfigStore.h`
- Modify: `src/CWConfigStore.m`
- Modify: `src/AppDelegate.m`
- Modify: `src/CWOverlayController.h`
- Modify: `src/CWOverlayController.m`
- Modify: `src/CWSettingsWindowController.m`
- Modify: `tests/CWTestDecision.m`
- Modify: `tests/CWTestConfigStore.m`

**Interfaces:**
- Consumes: `CWWiFiState`、`CWParseNetworksetupOutput`、`CWOverlayMode`（既有）。
- Produces（Task 4–7 依赖）：

```objc
// CWDecision.h
typedef NS_ENUM(NSInteger, CWTone) {
    CWToneRed = 0, CWToneOrange, CWToneAmber, CWToneBlue,
    CWTonePurple, CWToneGreen, CWToneGraphite,
};

extern const NSUInteger CWMaxMessageTextLength; // 200
extern NSString * const CWDefaultMessageText;
// @"当前网络 {WIFI_NAME}：请勿登录个人账号、传输敏感资料或进行敏感操作。"

@interface CWMessage : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *text;
+ (instancetype)messageWithIdentifier:(NSString *)identifier text:(NSString *)text;
@end

@interface CWNetworkEntry : NSObject
@property (nonatomic, copy, readonly) NSString *ssid;
@property (nonatomic, copy, readonly) NSString *messageID;
@property (nonatomic, readonly) CWTone tone;
+ (instancetype)entryWithSSID:(NSString *)ssid messageID:(NSString *)messageID tone:(CWTone)tone;
@end

NSString *CWRenderMessage(NSString *template, NSString *ssid);
BOOL CWIsValidMessageText(NSString * _Nullable text);
NSString *CWToneToString(CWTone tone);
BOOL CWToneFromString(NSString *string, CWTone *outTone);
CWNetworkEntry * _Nullable CWMatchedNetworkEntry(NSString * _Nullable ssid, NSArray<CWNetworkEntry *> *entries);
CWMessage * _Nullable CWMessageWithIdentifier(NSArray<CWMessage *> *messages, NSString *identifier);
NSArray<CWNetworkEntry *> *CWNetworkEntriesByAddingSSID(NSArray<CWNetworkEntry *> *entries, NSString *ssid, NSString *defaultMessageID);
NSArray<CWNetworkEntry *> *CWNetworkEntriesByRemovingIndex(NSArray<CWNetworkEntry *> *entries, NSUInteger index);

// CWConfigStore.h
@interface CWConfig : NSObject
@property (nonatomic, copy) NSArray<CWMessage *> *messages;
@property (nonatomic, copy) NSArray<CWNetworkEntry *> *networks;
@property (nonatomic) CWOverlayMode mode;
+ (instancetype)defaultConfig;
@end

// CWOverlayController.h
- (void)updateWithSSID:(nullable NSString *)ssid
               message:(nullable NSString *)message
                  tone:(CWTone)tone
                  mode:(CWOverlayMode)mode;
```

`CWMessage` 与 `CWNetworkEntry` 必须按全部字段实现 `isEqual:` 与 `hash`（设置窗口用 `isEqualToArray:` 比较）。

- [ ] **Step 1: 替换 `tests/CWTestDecision.m` 中过时的测试**

删除以下函数及 `connectedState` / `wifiOffState` 辅助函数：`testMatchingIsExactAndCaseSensitive`、`testEmptyNetworkListNeverMatches`、`testWarningHidesWhenNetworkChangesOrWiFiTurnsOff`、`testAddingNetworksRejectsEmptyAndDeduplicates`、`testRemovingNetworkByIndex`、`testMessageValidation`、`testDisplayMessageFallsBack`。保留解析测试与 `testModeStringRoundTrip`。

追加：

```objc
static CWNetworkEntry *entry(NSString *ssid, NSString *messageID, CWTone tone) {
    return [CWNetworkEntry entryWithSSID:ssid messageID:messageID tone:tone];
}

static void testRendersWiFiNamePlaceholder(void) {
    CWAssertEqualObjects(CWRenderMessage(@"网络 {WIFI_NAME} 请注意", @"Corp-WiFi"),
                         @"网络 Corp-WiFi 请注意");
    CWAssertEqualObjects(CWRenderMessage(@"{WIFI_NAME}-{WIFI_NAME}", @"A"), @"A-A");
    CWAssertEqualObjects(CWRenderMessage(@"无占位符", @"A"), @"无占位符");
    CWAssertEqualObjects(CWRenderMessage(@"未知 {OTHER} 占位", @"A"), @"未知 {OTHER} 占位");
    // 替换只做一遍，不递归
    CWAssertEqualObjects(CWRenderMessage(@"网络 {WIFI_NAME}", @"{WIFI_NAME}"), @"网络 {WIFI_NAME}");
    // SSID 中的正则/替换特殊字符按字面处理
    CWAssertEqualObjects(CWRenderMessage(@"网络 {WIFI_NAME}", @"A$\\{B}"), @"网络 A$\\{B}");
}

static void testMessageTextValidation(void) {
    CWAssertTrue(!CWIsValidMessageText(nil));
    CWAssertTrue(!CWIsValidMessageText(@"   \n\t"));
    CWAssertTrue(CWIsValidMessageText(@"注意网络安全"));
    NSString *tooLong = [@"" stringByPaddingToLength:CWMaxMessageTextLength + 1
                                          withString:@"a" startingAtIndex:0];
    CWAssertTrue(!CWIsValidMessageText(tooLong));
    CWAssertTrue(CWIsValidMessageText([tooLong substringToIndex:CWMaxMessageTextLength]));
}

static void testToneStringRoundTrip(void) {
    CWTone parsed = CWToneGreen;
    CWAssertTrue(CWToneFromString(CWToneToString(CWToneRed), &parsed));
    CWAssertEqualIntegers(parsed, CWToneRed);
    CWAssertTrue(CWToneFromString(@"blue", &parsed));
    CWAssertEqualIntegers(parsed, CWToneBlue);
    CWAssertTrue(CWToneFromString(@"graphite", &parsed));
    CWAssertEqualIntegers(parsed, CWToneGraphite);
    CWAssertTrue(!CWToneFromString(@"pink", &parsed));
    CWAssertEqualIntegers(parsed, CWToneGraphite); // 失败时不写 out 参数
}

static void testMatchingUsesExactCaseSensitiveSSID(void) {
    NSArray *entries = @[entry(@"Corp-WiFi", @"m1", CWToneRed)];
    CWAssertTrue(CWMatchedNetworkEntry(@"Corp-WiFi", entries) != nil);
    CWAssertTrue(CWMatchedNetworkEntry(@"corp-wifi", entries) == nil);
    CWAssertTrue(CWMatchedNetworkEntry(@"Corp-WiFi ", entries) == nil);
    CWAssertTrue(CWMatchedNetworkEntry(nil, entries) == nil);
    CWAssertTrue(CWMatchedNetworkEntry(@"Corp-WiFi", @[]) == nil);
}

static void testAddingAndRemovingEntries(void) {
    NSArray *entries = CWNetworkEntriesByAddingSSID(@[], @"", @"m1");
    CWAssertEqualIntegers(entries.count, 0);

    entries = CWNetworkEntriesByAddingSSID(@[], @"Corp", @"m1");
    entries = CWNetworkEntriesByAddingSSID(entries, @"Corp", @"m2");
    CWAssertEqualIntegers(entries.count, 1);
    CWAssertEqualObjects(entries[0].messageID, @"m1");
    CWAssertEqualIntegers(entries[0].tone, CWToneRed);

    entries = CWNetworkEntriesByAddingSSID(entries, @"Home", @"m2");
    CWAssertEqualIntegers(entries.count, 2);
    CWAssertEqualObjects(CWNetworkEntriesByRemovingIndex(entries, 0).firstObject.ssid, @"Home");
    CWAssertEqualIntegers(CWNetworkEntriesByRemovingIndex(entries, 99).count, 2);
}

static void testModelEquality(void) {
    CWAssertEqualObjects(entry(@"A", @"m1", CWToneBlue), entry(@"A", @"m1", CWToneBlue));
    CWAssertTrue(![entry(@"A", @"m1", CWToneBlue) isEqual:entry(@"A", @"m1", CWToneRed)]);
    CWMessage *m1 = [CWMessage messageWithIdentifier:@"m1" text:@"x"];
    CWMessage *m2 = [CWMessage messageWithIdentifier:@"m1" text:@"x"];
    CWMessage *m3 = [CWMessage messageWithIdentifier:@"m1" text:@"y"];
    CWAssertEqualObjects(m1, m2);
    CWAssertTrue(![m1 isEqual:m3]);
}

static void testMessageLookup(void) {
    NSArray *messages = @[[CWMessage messageWithIdentifier:@"m1" text:@"a"],
                          [CWMessage messageWithIdentifier:@"m2" text:@"b"]];
    CWAssertEqualObjects(CWMessageWithIdentifier(messages, @"m2").text, @"b");
    CWAssertTrue(CWMessageWithIdentifier(messages, @"missing") == nil);
}
```

把这些函数加入 `CWRunDecisionTests()`。

- [ ] **Step 2: 运行测试确认失败**

Run: `make test`
Expected: 编译失败，`CWMessage`、`CWNetworkEntry`、`CWTone` 等未声明（红）。

- [ ] **Step 3: 在 `CWDecision.h/.m` 实现模型与规则**

规则：
- `CWDefaultMessageText` 逐字：`当前网络 {WIFI_NAME}：请勿登录个人账号、传输敏感资料或进行敏感操作。`
- `CWRenderMessage`：`template` 为 nil 时按 `@""`；`ssid` 为 nil 时按 `@""`；用字面量替换（`stringByReplacingOccurrencesOfString:`），只调用一次，不循环。
- `CWIsValidMessageText`：非 nil、去首尾空白后非空、`length <= 200`。
- `CWToneToString`：返回 `red`/`orange`/`amber`/`blue`/`purple`/`green`/`graphite`；未知枚举值返回 `red`。
- `CWToneFromString`：匹配时写入 `outTone` 返回 `YES`，否则不写返回 `NO`。
- `CWMatchedNetworkEntry`：`ssid` 为 nil 返回 nil；返回第一个 `ssid` 完全相同的条目。
- `CWMessageWithIdentifier`：线性查找，找不到返回 nil。
- `CWNetworkEntriesByAddingSSID`：`ssid.length == 0` 或已存在完全相同的 SSID → 返回原数组；否则追加 `entry(ssid, defaultMessageID, CWToneRed)`。
- `CWNetworkEntriesByRemovingIndex`：越界返回原数组。
- `CWMessage`/`CWNetworkEntry` 的 `isEqual:`/`hash` 覆盖全部字段。

- [ ] **Step 4: 更新 `CWConfigStore.h/.m` 为 v2**

`CWConfig` 字段：`messages`、`networks`（`CWNetworkEntry`）、`mode`。`+defaultConfig`：一条默认文案（随机 UUID）、空网络、`CWOverlayModeBanner`。

加载规则：
- 文件不存在 → 默认配置。
- JSON 非法、根非字典、`messages` 存在但不是数组、`networks` 存在但不是数组 → 损坏流程（备份 `config.json.corrupt-<时间戳>`、警告、返回默认）。
- `version` 缺失或为 1 → **迁移**：`networks` 必须是字符串数组（否则损坏）；创建默认文案；每个 SSID 变为 `{ssid, 默认文案 id, red}`；`mode` 用 `CWOverlayModeFromString` 解析，非法回退 banner；忽略旧 `message` 字段；迁移成功后立即尽力写回 v2（写失败不影响内存结果，不弹损坏警告）。
- v2（`version >= 2`）：`messages` 数组元素须为字典且含字符串 `id`、`text`；丢弃 `id` 为空、`text` 非法（空白或超 200）或 `id` 重复（保留首个）的项；清洗后为空 → 生成默认文案。`networks` 元素须为字典且含非空字符串 `ssid`；重复 SSID 丢弃后者；`messageID` 缺失或不存在 → 第一条文案的 id；`tone` 非法 → `red`。`mode` 同上。
- 损坏备份与权限行为保持 v1 实现。

保存规则：写 `version: 2`、`mode` 字符串、`messages`（`id`/`text`）、`networks`（`ssid`/`messageID`/`tone` 字符串）；原子写；目录 `0700`、文件 `0600`。

- [ ] **Step 5: 更新 `tests/CWTestConfigStore.m`**

保留 `testCorruptJSONIsBackedUp` 与 `testWrongNetworksTypeIsCorrupt`（后者使用 `version: 1` + `"networks": "not-an-array"`）。替换其余测试：

```objc
static void writeJSON(NSDictionary *json, NSURL *directory) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:NULL];
    [data writeToURL:[directory URLByAppendingPathComponent:@"config.json"] atomically:YES];
}

static NSDictionary *readJSON(NSURL *directory) {
    NSData *data = [NSData dataWithContentsOfURL:[directory URLByAppendingPathComponent:@"config.json"]];
    return [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
}

static void testMissingConfigReturnsDefaults(void) {
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:makeTempDirectory()];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.messages.count, 1);
    CWAssertEqualObjects(config.messages[0].text, CWDefaultMessageText);
    CWAssertEqualIntegers(config.networks.count, 0);
    CWAssertEqualIntegers(config.mode, CWOverlayModeBanner);
    CWAssertEqualObjects(store.lastLoadWarning, @"");
}

static void testMigratesVersion1Config(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @1, @"networks": @[@"A", @"B "],
                 @"mode": @"border", @"message": @"旧文案" }, directory);
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.messages.count, 1);
    CWAssertEqualObjects(config.messages[0].text, CWDefaultMessageText);
    CWAssertEqualIntegers(config.networks.count, 2);
    CWAssertEqualObjects(config.networks[0].ssid, @"A");
    CWAssertEqualObjects(config.networks[1].ssid, @"B ");
    CWAssertEqualObjects(config.networks[0].messageID, config.messages[0].identifier);
    CWAssertEqualIntegers(config.networks[0].tone, CWToneRed);
    CWAssertEqualIntegers(config.mode, CWOverlayModeBorder);
    CWAssertEqualObjects(store.lastLoadWarning, @"");
}

static void testMigrationWritesBackV2(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @1, @"networks": @[@"A"], @"mode": @"card" }, directory);
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    (void)[store loadConfig];
    CWAssertEqualIntegers([readJSON(directory)[@"version"] integerValue], 2);
}

static void testCleansMessagesAndNetworks(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{
        @"version": @2, @"mode": @"card",
        @"messages": @[
            @{ @"id": @"m1", @"text": @"注意 {WIFI_NAME}" },
            @{ @"id": @"m1", @"text": @"重复 id" },
            @{ @"id": @"", @"text": @"空 id" },
            @{ @"id": @"m2", @"text": @"   " },
        ],
        @"networks": @[
            @{ @"ssid": @"A", @"messageID": @"missing", @"tone": @"bogus" },
            @{ @"ssid": @"A", @"messageID": @"m1", @"tone": @"blue" },
            @{ @"ssid": @"", @"messageID": @"m1", @"tone": @"red" },
            @{ @"ssid": @"B", @"messageID": @"m1", @"tone": @"green" },
        ],
    }, directory);
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.messages.count, 1);
    CWAssertEqualObjects(config.messages[0].identifier, @"m1");
    CWAssertEqualIntegers(config.networks.count, 2);
    CWAssertEqualObjects(config.networks[0].ssid, @"A");
    CWAssertEqualObjects(config.networks[0].messageID, @"m1");
    CWAssertEqualIntegers(config.networks[0].tone, CWToneRed);
    CWAssertEqualObjects(config.networks[1].ssid, @"B");
    CWAssertEqualIntegers(config.networks[1].tone, CWToneGreen);
    CWAssertEqualIntegers(config.mode, CWOverlayModeCard);
}

static void testEmptyMessagesGetDefault(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @2, @"messages": @[],
                 @"networks": @[@{ @"ssid": @"A", @"messageID": @"gone", @"tone": @"blue" }] },
              directory);
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [store loadConfig];
    CWAssertEqualIntegers(config.messages.count, 1);
    CWAssertEqualObjects(config.networks[0].messageID, config.messages[0].identifier);
}

static void testRoundTripV2AndPermissions(void) {
    NSURL *directory = makeTempDirectory();
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [CWConfig defaultConfig];
    config.mode = CWOverlayModeBorder;
    config.messages = @[[CWMessage messageWithIdentifier:@"m1" text:@"自定义 {WIFI_NAME}"],
                        [CWMessage messageWithIdentifier:@"m2" text:@"第二条"]];
    config.networks = @[[CWNetworkEntry entryWithSSID:@"Corp-WiFi" messageID:@"m2" tone:CWTonePurple],
                        [CWNetworkEntry entryWithSSID:@"Home " messageID:@"m1" tone:CWToneGreen]];
    NSError *error = nil;
    CWAssertTrue([store saveConfig:config error:&error]);

    CWConfig *loaded = [store loadConfig];
    CWAssertEqualIntegers(loaded.mode, CWOverlayModeBorder);
    CWAssertEqualObjects(loaded.messages, config.messages);
    CWAssertEqualObjects(loaded.networks, config.networks);

    NSDictionary *fileAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:store.configFileURL.path error:NULL];
    CWAssertEqualIntegers((NSInteger)[fileAttributes[NSFilePosixPermissions] unsignedLongValue], 0600);
    NSDictionary *directoryAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:directory.path error:NULL];
    CWAssertEqualIntegers((NSInteger)[directoryAttributes[NSFilePosixPermissions] unsignedLongValue], 0700);
}

static void testUnknownModeIsSanitized(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @2, @"mode": @"bogus", @"messages": @[] }, directory);
    CWConfig *config = [[[CWConfigStore alloc] initWithDirectoryURL:directory] loadConfig];
    CWAssertEqualIntegers(config.mode, CWOverlayModeBanner);
}
```

在 `CWRunConfigStoreTests()` 中注册全部测试。

- [ ] **Step 6: 最小适配其余消费者，保持构建可用**

- `src/AppDelegate.m`：用 `CWMatchedNetworkEntry` 判定命中；命中时取 `CWMessageWithIdentifier`，用 `CWRenderMessage(message.text, ssid)` 渲染后传给覆盖层；未命中传 nil。
- `src/CWOverlayController.h/.m`：API 改为 `updateWithSSID:message:tone:mode:`（本任务中视图仍忽略 tone，Task 7 使用）；可见条件为 `ssid != nil && message != nil`；刷新键包含 `mode|ssid|message|tone`；内部不再调用旧的匹配/显示函数。
- `src/CWSettingsWindowController.m`：名单行显示 `entry.ssid`；删除按 entry 下标；“添加当前网络”走 `CWNetworkEntriesByAddingSSID(entries, ssid, config.messages.firstObject.identifier)`；原“警示语”编辑框暂时绑定 `config.messages.firstObject.text`，使用 `CWIsValidMessageText` 与 `CWMaxMessageTextLength`（Task 4 会替换为文案库编辑器）。
- 删除 `CWDecision` 中已无调用者的旧函数（`CWIsNetworkMatched`、`CWShouldShowWarning`、`CWNetworksByAddingNetwork`、`CWNetworksByRemovingNetworkAtIndex`、`CWIsValidMessage`、`CWDisplayMessage`、`CWMaxMessageLength`）及其引用。

- [ ] **Step 7: 运行测试确认通过**

Run: `make test`
Expected: `ALL TESTS PASSED`。

- [ ] **Step 8: 构建并启动验证**

Run: `make build && open dist/WiFiSentry.app && sleep 2 && pgrep -x WiFiSentry && killall WiFiSentry`
Expected: 构建无警告，应用正常启动退出。

- [ ] **Step 9: 提交**

```bash
git add src tests
git commit -m "feat: migrate config and warning model to per-network messages and tones"
```

---

### Task 4: 设置窗口：文案管理区

**Files:**
- Create: `src/CWMessageEditorView.h`
- Create: `src/CWMessageEditorView.m`
- Modify: `src/CWSettingsWindowController.m`
- Modify: `Makefile`（无需改动，`src/*.m` wildcard 自动包含；确认即可）

**Interfaces:**
- Consumes: `CWMessage`、`CWIsValidMessageText`、`CWMaxMessageTextLength`（Task 3）。
- Produces:

```objc
@interface CWMessageEditorView : NSView
- (instancetype)initWithMessages:(NSArray<CWMessage *> *)messages
                inUseMessageIDs:(NSSet<NSString *> *)inUseMessageIDs;
@property (nonatomic, copy, nullable) void (^onMessagesChanged)(NSArray<CWMessage *> *messages);
- (void)updateMessages:(NSArray<CWMessage *> *)messages
       inUseMessageIDs:(NSSet<NSString *> *)inUseMessageIDs;
@end
```

- [ ] **Step 1: 实现 `CWMessageEditorView`**

结构：
- 竖向：文案选择列表（每行一个文案的单行摘要，选中行高亮；可点击切换）、多行编辑框（`NSTextView` + 滚动）、`添加` / `删除` 按钮、`{WIFI_NAME} 会替换为当前网络名称` 说明、`N / 200` 计数、红色校验提示（默认隐藏）。
- 选中行切换时把该文案文本装入编辑框。
- 编辑：`textView:shouldChangeTextInRange:replacementString:` 拒绝超过 200 的新长度（beep + 提示 `最多 200 字`）；纯空白时显示 `文案不能为空` 且不提交；合法时更新对应 `CWMessage` 并回调 `onMessagesChanged`。
- `添加`：新建 `CWMessage`（UUID 标识，默认文本 `新提醒：{WIFI_NAME}`），选中并聚焦。
- `删除`：至少保留一条（只有一条时按钮禁用）；若该文案 ID 在 `inUseMessageIDs` 中，弹 `NSAlert` 说明“该文案正被网络使用，请先修改这些网络”，不删除；否则删除并回调。
- `updateMessages:inUseMessageIDs:` 重建列表并保持选择（若原选择不存在则选第一条）。

- [ ] **Step 2: 接入设置窗口**

在“受监控的 Wi‑Fi”区之前加入“文案”区：
- 创建 `CWMessageEditorView`，初始数据来自 `config.messages`，`inUseMessageIDs` = 当前网络引用的集合。
- `onMessagesChanged`：`config.messages = messages`；保存失败弹错并回滚；成功则刷新网络行下拉（Task 5 提供的方法；本任务至少调用现有刷新）并通知 delegate。
- 每次网络名单变化后调用 `updateMessages:inUseMessageIDs:` 更新“使用中”集合。
- 删除原“警示语”单框编辑（已由文案库取代）。

- [ ] **Step 3: 构建与测试**

Run: `make build && make test`
Expected: 无警告；`ALL TESTS PASSED`。

- [ ] **Step 4: 手动走查（可在本机完成的部分）**

Run: `make run`，通过菜单栏打开设置。
Expected：
1. 文案区显示默认文案，编辑后计数更新，超过 200 字被拒绝，清空显示红色提示且不保存。
2. 添加第二条文案，可切换编辑。
3. 尝试删除被网络使用的文案 → 弹出阻止提示；删除未被使用的文案 → 成功。
4. 只有一条文案时删除按钮禁用。
5. 退出重启后文案列表恢复。

- [ ] **Step 5: 提交**

```bash
git add src/CWMessageEditorView.h src/CWMessageEditorView.m src/CWSettingsWindowController.m
git commit -m "feat: add the message library editor to settings"
```

---

### Task 5: 设置窗口：网络行的文案与色调选择

**Files:**
- Create: `src/CWToneStyle.h`
- Create: `src/CWToneStyle.m`
- Modify: `src/CWSettingsWindowController.m`

**Interfaces:**
- Consumes: `CWNetworkEntry`、`CWTone`、`CWToneToString`、`CWMessageWithIdentifier`（Task 3/4）；`CWMessageEditorView` 的 `onMessagesChanged`（Task 4）。
- Produces: 每个网络行修改后都会保存配置并回调 `settingsController:didChangeConfig:`；`- (void)rebuildNetworkRows` 供文案变更时调用；`CWToneStyle`（Task 7 在视图中复用）：

```objc
// CWToneStyle.h
@interface CWToneStyle : NSObject
+ (NSColor *)accentColorForTone:(CWTone)tone;
+ (NSColor *)backgroundColorForTone:(CWTone)tone;
+ (NSString *)localizedNameForTone:(CWTone)tone;
+ (NSImage *)swatchImageForTone:(CWTone)tone;
@end
```

- [ ] **Step 1: 实现 `CWToneStyle`**

按设计 §7 的建议色值实现七种色调：`accentColorForTone:` 返回强调色，`backgroundColorForTone:` 返回深色背景（必须足够深以承载白字），`localizedNameForTone:` 返回中文名（红/橙/琥珀/蓝/紫/绿/石墨），`swatchImageForTone:` 返回 12×12 圆角色块。

- [ ] **Step 2: 扩展网络行**

每行变为：
- SSID 标签（可截断中间）。
- `NSPopUpButton` 文案选择：条目按 `config.messages` 顺序，`representedObject` 为文案 id，当前选中为 `entry.messageID`。
- `NSPopUpButton` 色调选择：七种色调的本地化名称，菜单项带 `CWToneStyle` 生成的色块图标。
- `删除` 按钮。
- 行高相应增大；列表滚动。

- [ ] **Step 3: 行为**

- 修改文案或色调 → 用新的 `CWNetworkEntry` 替换对应项 → 保存 → 成功后通知 delegate；失败弹错并回滚。
- 文案被删除或不可用时，下拉必须回退到第一条文案并保存。
- 文案库变化后调用 `rebuildNetworkRows`，保留每个网络的当前选择（若仍存在）。

- [ ] **Step 4: 构建与测试**

Run: `make build && make test`
Expected: 无警告；`ALL TESTS PASSED`。

- [ ] **Step 5: 手动走查**

Expected：每个网络行可切换文案与色调；切换后重启仍保持；删除正在使用的文案被阻止；新增网络默认第一条文案 + 红色。

- [ ] **Step 6: 提交**

```bash
git add src/CWToneStyle.h src/CWToneStyle.m src/CWSettingsWindowController.m
git commit -m "feat: choose a message and tone per monitored network"
```

---

### Task 6: 开放网络提醒（判定、设置与接线）

**Files:**
- Modify: `src/CWDecision.h`
- Modify: `src/CWDecision.m`
- Modify: `src/CWConfigStore.h`
- Modify: `src/CWConfigStore.m`
- Modify: `src/CWWiFiProbe.h/.m`
- Modify: `src/CWWiFiMonitor.h/.m`
- Modify: `src/CWSettingsWindowController.m`
- Modify: `src/AppDelegate.m`
- Modify: `tests/CWTestDecision.m`
- Modify: `tests/CWTestConfigStore.m`
- Modify: `tests/CWTestWiFiMonitor.m`

**Interfaces:**
- Consumes: `CWMessage`、`CWNetworkEntry`、`CWMatchedNetworkEntry`、`CWTone`（Task 3）；`CWToneStyle`（Task 5）；`CWMessageEditorView` 的 in-use 集合（Task 4）。
- Produces:

```objc
typedef NS_ENUM(NSInteger, CWWiFiSecurity) {
    CWWiFiSecurityUnknown = 0,
    CWWiFiSecurityOpen,
    CWWiFiSecurityWEP,
    CWWiFiSecurityOWE,
    CWWiFiSecurityWPA,
    CWWiFiSecurityWPA2,
    CWWiFiSecurityWPA3,
    CWWiFiSecurityEnterprise,
};

NSString *CWWiFiSecurityDisplayName(CWWiFiSecurity security);
BOOL CWSecurityIsInsecure(CWWiFiSecurity security, BOOL treatWEPAsInsecure);

@interface CWOpenNetworkRule : NSObject
@property (nonatomic) BOOL enabled;
@property (nonatomic, copy) NSString *messageID;
@property (nonatomic) CWTone tone;
@property (nonatomic) BOOL treatWEPAsInsecure;
+ (instancetype)defaultRuleWithMessageID:(NSString *)messageID;
@end

@interface CWWarningSelection : NSObject
@property (nonatomic, copy, readonly) NSString *messageTemplate;
@property (nonatomic, readonly) CWTone tone;
@end

CWWarningSelection * _Nullable CWSelectWarning(CWWiFiState *state,
                                               NSArray<CWNetworkEntry *> *networks,
                                               NSArray<CWMessage *> *messages,
                                               CWOpenNetworkRule *openRule);

// CWWiFiState 新增安全类型（旧工厂 stateWithKind:ssid:detail: 保留，security 为 Unknown）
@property (nonatomic, readonly) CWWiFiSecurity security;
+ (instancetype)stateWithKind:(CWWiFiStateKind)kind
                        ssid:(nullable NSString *)ssid
                    security:(CWWiFiSecurity)security
                      detail:(NSString *)detail;

// CWWiFiProbe 与 CWWiFiMonitor 新增
- (CWWiFiSecurity)security;
@property (nonatomic, readonly) CWWiFiSecurity security; // monitor

// CWConfig 新增
@property (nonatomic, strong) CWOpenNetworkRule *openNetwork;
```

- [ ] **Step 1: 追加失败的判定测试**

在 `tests/CWTestDecision.m` 中加入：

```objc
static void testSecurityClassification(void) {
    CWAssertTrue(CWSecurityIsInsecure(CWWiFiSecurityOpen, NO));
    CWAssertTrue(CWSecurityIsInsecure(CWWiFiSecurityOpen, YES));
    CWAssertTrue(!CWSecurityIsInsecure(CWWiFiSecurityWEP, NO));
    CWAssertTrue(CWSecurityIsInsecure(CWWiFiSecurityWEP, YES));
    CWAssertTrue(!CWSecurityIsInsecure(CWWiFiSecurityWPA2, YES));
    CWAssertTrue(!CWSecurityIsInsecure(CWWiFiSecurityOWE, YES));
    CWAssertTrue(!CWSecurityIsInsecure(CWWiFiSecurityUnknown, YES));
}

static void testSelectsWarningBySSIDThenOpenRule(void) {
    NSArray *messages = @[[CWMessage messageWithIdentifier:@"m1" text:@"默认"],
                          [CWMessage messageWithIdentifier:@"m2" text:@"开放"]];
    CWOpenNetworkRule *rule = [CWOpenNetworkRule defaultRuleWithMessageID:@"m2"];
    rule.tone = CWToneAmber;
    CWWiFiState *openState = [CWWiFiState stateWithKind:CWWiFiStateKindConnected
                                                   ssid:@"Cafe"
                                               security:CWWiFiSecurityOpen
                                                 detail:@"已连接"];

    CWWarningSelection *selection = CWSelectWarning(openState, @[], messages, rule);
    CWAssertEqualObjects(selection.messageTemplate, @"开放");
    CWAssertEqualIntegers(selection.tone, CWToneAmber);

    NSArray *networks = @[[CWNetworkEntry entryWithSSID:@"Cafe" messageID:@"m1" tone:CWToneBlue]];
    selection = CWSelectWarning(openState, networks, messages, rule);
    CWAssertEqualObjects(selection.messageTemplate, @"默认");
    CWAssertEqualIntegers(selection.tone, CWToneBlue);

    rule.enabled = NO;
    CWAssertTrue(CWSelectWarning(openState, @[], messages, rule) == nil);
    rule.enabled = YES;

    CWWiFiState *secureState = [CWWiFiState stateWithKind:CWWiFiStateKindConnected
                                                    ssid:@"Home"
                                                security:CWWiFiSecurityWPA2
                                                  detail:@"已连接"];
    CWAssertTrue(CWSelectWarning(secureState, @[], messages, rule) == nil);
}

static void testOpenRuleRequiresConnectedState(void) {
    NSArray *messages = @[[CWMessage messageWithIdentifier:@"m1" text:@"x"]];
    CWOpenNetworkRule *rule = [CWOpenNetworkRule defaultRuleWithMessageID:@"m1"];
    CWWiFiState *offState = [CWWiFiState stateWithKind:CWWiFiStateKindWiFiOff
                                                 ssid:nil
                                             security:CWWiFiSecurityUnknown
                                               detail:@"Wi-Fi 已关闭"];
    CWAssertTrue(CWSelectWarning(offState, @[], messages, rule) == nil);
}
```

加入 `CWRunDecisionTests()`。

- [ ] **Step 2: 运行测试确认失败**

Run: `make test`
Expected: 编译失败，`CWWiFiSecurity`、`CWOpenNetworkRule`、`CWSelectWarning` 等未声明（红）。

- [ ] **Step 3: 实现安全类型与警告选择**

规则：
- `CWWiFiSecurityDisplayName`：Unknown → `安全类型未知`；Open → `开放（无加密）`；WEP → `WEP（已不安全）`；OWE → `OWE（加密，无密码）`；WPA/WPA2/WPA3 → 对应名称；Enterprise → `企业级`。
- `CWSecurityIsInsecure`：Open 永远 YES；WEP 返回 `treatWEPAsInsecure`；其余（含 OWE、Unknown）返回 NO。
- `CWOpenNetworkRule` 默认：`enabled = YES`、`tone = CWToneAmber`、`treatWEPAsInsecure = YES`。
- `CWSelectWarning`：仅处理 `state.kind == CWWiFiStateKindConnected`；先查 SSID 名单条目，命中则用其 `messageID` 对应文案与 `tone`；否则若 `openRule.enabled` 且 `CWSecurityIsInsecure(state.security, openRule.treatWEPAsInsecure)`，用规则的 `messageID` 与 `tone`；`messageID` 找不到时回退第一条文案；没有任何文案时返回 nil。返回的 `messageTemplate` 是未渲染模板。
- `CWWiFiState` 增加 `security`，`isEqualToState:` 比较它；旧工厂 `stateWithKind:ssid:detail:` 以 `CWWiFiSecurityUnknown` 调用新工厂。

- [ ] **Step 4: 追加失败的配置测试**

在 `tests/CWTestConfigStore.m` 中加入：

```objc
static void testOpenNetworkRuleDefaultsAndRoundTrip(void) {
    NSURL *directory = makeTempDirectory();
    CWConfigStore *store = [[CWConfigStore alloc] initWithDirectoryURL:directory];
    CWConfig *config = [CWConfig defaultConfig];
    CWAssertTrue(config.openNetwork.enabled);
    CWAssertEqualIntegers(config.openNetwork.tone, CWToneAmber);
    CWAssertTrue(config.openNetwork.treatWEPAsInsecure);
    CWAssertEqualObjects(config.openNetwork.messageID, config.messages[0].identifier);

    config.openNetwork.enabled = NO;
    config.openNetwork.tone = CWTonePurple;
    config.openNetwork.treatWEPAsInsecure = NO;
    NSError *error = nil;
    CWAssertTrue([store saveConfig:config error:&error]);

    CWConfig *loaded = [store loadConfig];
    CWAssertTrue(!loaded.openNetwork.enabled);
    CWAssertEqualIntegers(loaded.openNetwork.tone, CWTonePurple);
    CWAssertTrue(!loaded.openNetwork.treatWEPAsInsecure);
    CWAssertEqualObjects(loaded.openNetwork.messageID, loaded.messages[0].identifier);
}

static void testOpenNetworkRuleMessageFallsBackToFirstMessage(void) {
    NSURL *directory = makeTempDirectory();
    writeJSON(@{ @"version": @2,
                 @"messages": @[@{ @"id": @"m1", @"text": @"hi" }],
                 @"networks": @[],
                 @"openNetwork": @{ @"enabled": @YES, @"messageID": @"gone", @"tone": @"bogus" } },
              directory);
    CWConfig *config = [[[CWConfigStore alloc] initWithDirectoryURL:directory] loadConfig];
    CWAssertEqualObjects(config.openNetwork.messageID, @"m1");
    CWAssertEqualIntegers(config.openNetwork.tone, CWToneAmber);
}
```

加入 `CWRunConfigStoreTests()`。

- [ ] **Step 5: 实现配置中的 `openNetwork`**

- `CWConfig` 增加 `openNetwork`；`defaultConfig` 用 `defaultRuleWithMessageID:messages[0].identifier`。
- 加载：`openNetwork` 缺失或非字典 → 默认规则；`enabled`/`treatWEPAsInsecure` 非布尔 → 默认值；`tone` 非法 → amber；`messageID` 不存在 → 第一条文案。
- 保存：写入 `enabled`、`messageID`、`tone` 字符串、`treatWEPAsInsecure`。
- v1 迁移时生成默认规则。

- [ ] **Step 6: 追加失败的监视器测试**

`tests/CWTestWiFiMonitor.m`：给 `FakeWiFiProbe` 增加 `@property (nonatomic) CWWiFiSecurity security;`，并加入：

```objc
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
```

加入 `CWRunWiFiMonitorTests()`。

- [ ] **Step 7: 实现探测与监视器的安全类型**

- `CWSystemWiFiProbe`：用 `CWInterface.security` 映射到 `CWWiFiSecurity`（映射表见设计 §7）；无接口或未连接时返回 Unknown。
- `CWWiFiMonitor`：已连接时把 probe 的 security 放进状态，否则 Unknown；变更检测包含 security；`@property (readonly) CWWiFiSecurity security` 返回 `state.security`。

- [ ] **Step 8: 设置窗口与 `AppDelegate` 接线**

设置窗口：
- 在“受监控的 Wi‑Fi”之后加“开放网络提醒”区：复选 `连接到开放（无密码）网络时提醒`、文案下拉、色调下拉（带色块）、复选 `把 WEP 网络也视为不安全`。
- 状态区已连接时增加一行 `当前网络安全：<CWWiFiSecurityDisplayName>`。
- 计算“使用中”文案集合时必须包含 `config.openNetwork.messageID`；文案库变化后重建网络行与开放规则的下拉。
- 所有改动走与其他设置相同的保存/回滚路径。

`AppDelegate`：
- 用 `CWSelectWarning` 计算当前选择；`isMatched = selection != nil`。
- 有选择时用 `CWRenderMessage(selection.messageTemplate, _state.ssid)` 与 `selection.tone` 更新覆盖层；无选择时传 nil。

- [ ] **Step 9: 构建与测试**

Run: `make build && make test`
Expected: 无警告；`ALL TESTS PASSED`。

- [ ] **Step 10: 手动走查**

Run: `make run`
Expected：
1. 设置页出现“开放网络提醒”区，四项控件可修改，重启后保持。
2. 状态区显示当前网络安全类型（本机应为 `WPA2`）。
3. 关闭规则后配置保存为关闭。
4. 本机没有开放接入点，无法实际连接开放网络：判定逻辑由单元测试覆盖，真实开放网络上的显示记为“待人工”。

- [ ] **Step 11: 提交**

```bash
git add src tests
git commit -m "feat: warn on open and insecure Wi-Fi networks"
```

---

### Task 7: 覆盖层：模板文案与色调（三种样式）

**Files:**
- Modify: `src/CWOverlayController.m`
- Modify: `src/CWBannerView.h/.m`
- Modify: `src/CWCardView.h/.m`
- Modify: `src/CWBorderView.h/.m`

**Interfaces:**
- Consumes: `CWToneStyle`（Task 5）、`CWTone`、`CWRenderMessage`（Task 3）、覆盖层 API `updateWithSSID:message:tone:mode:`（Task 3）。
- Produces: 三种视图统一为 `initWithMessage:tone:`，完整的模板文案与色调显示。

- [ ] **Step 1: 让三种视图使用“文案 + 色调”**

- 移除固定标题 `网络安全警告` 与独立的 `当前网络：<SSID>` 行；主文本就是传入的渲染后文案。
- 保留警告三角图标，颜色用强调色。
- 背景、描边/强调条、图标使用该色调（`CWToneStyle`）；正文白色。
- 三种视图接口统一为 `initWithMessage:tone:`。
- 布局、点击穿透、置顶、每屏一份等行为保持不变。

- [ ] **Step 2: 构建与测试**

Run: `make build && make test`
Expected: 无警告；`ALL TESTS PASSED`。

- [ ] **Step 3: 运行验证（不修改系统网络）**

Run: `make run`
Expected：在设置中把当前网络加入名单并选择不同色调，覆盖层出现且颜色变化；切换模式三种样式都可显示。验证时只在本地配置中使用真实 SSID，结束后删除该配置，绝不写进仓库或截图。

- [ ] **Step 4: 提交**

```bash
git add src
git commit -m "feat: render configurable messages and tones in all warning styles"
```

---

### Task 8: 截图工具与图片

**Files:**
- Create: `tools/screenshots.m`
- Modify: `Makefile`
- Create: `docs/images/banner-red.png`
- Create: `docs/images/banner-blue.png`
- Create: `docs/images/card-amber.png`
- Create: `docs/images/card-purple.png`
- Create: `docs/images/border-green.png`
- Create: `docs/images/border-graphite.png`

**Interfaces:**
- Consumes: `CWBannerView`、`CWCardView`、`CWBorderView`（`initWithMessage:tone:`）、`CWToneStyle`、`CWRenderMessage`。
- Produces: `make screenshots` 目标与六张虚构数据图片，供 README 引用。

- [ ] **Step 1: 编写 `tools/screenshots.m`**

规则：
- 只链接 `src/CWDecision.m`、`src/CWToneStyle.m`、`src/CWBannerView.m`、`src/CWCardView.m`、`src/CWBorderView.m`。**不得**链接或读取 `CWWiFiProbe`、`CWWiFiMonitor`、`CWConfigStore`、`AppDelegate`，因此不可能读到真实 SSID 或配置。
- 使用固定虚构 SSID `Studio-WiFi` 与演示文案 `当前网络 {WIFI_NAME}：这是用于文档演示的提醒文案。`，先 `CWRenderMessage` 再传给视图。
- 对每种截图：创建视图（banner 宽 1440；card 宽 420；border 用主屏 `frame` 大小的离屏窗口，内容视图为 `CWBorderView`），`layoutSubtreeIfNeeded` 后用 `bitmapImageRepForCachingDisplayInRect:` + `cacheDisplayInRect:toBitmapImageRep:` 渲染，PNG 写入 `docs/images/`。
- 文件与色调：`banner-red`、`banner-blue`、`card-amber`、`card-purple`、`border-green`、`border-graphite`。

- [ ] **Step 2: 添加 Makefile 目标**

```makefile
SCREENSHOT_SOURCES := tools/screenshots.m src/CWDecision.m src/CWToneStyle.m \
                      src/CWBannerView.m src/CWCardView.m src/CWBorderView.m

screenshots:
	@mkdir -p "$(BUILD_DIR)" docs/images
	$(CC) $(CFLAGS) -Isrc $(SCREENSHOT_SOURCES) $(FRAMEWORKS) -o "$(BUILD_DIR)/screenshots"
	"$(BUILD_DIR)/screenshots"
```

把 `screenshots` 加入 `.PHONY`。

- [ ] **Step 3: 生成并检查**

Run: `make screenshots && ls -la docs/images/`
Expected: 六张 PNG，非空。

人工检查图片：只出现 `Studio-WiFi` 与演示文案，不含任何真实网络名、用户名、菜单栏或桌面内容。

- [ ] **Step 4: 提交**

```bash
git add tools/screenshots.m Makefile docs/images
git commit -m "docs: add reproducible fake-data screenshots"
```

---

### Task 9: 文档基座（.gitignore、LICENSE、AGENTS.md）

**Files:**
- Modify: `.gitignore`
- Create: `LICENSE`
- Create: `AGENTS.md`

**Interfaces:**
- Consumes: 无。
- Produces: 仓库忽略规则、MIT 许可证与 agent 约定，供后续文档任务引用。

- [ ] **Step 1: 扩充 `.gitignore`**

```gitignore
build/
dist/
.DS_Store
.superpowers/
*.dSYM
.vscode/
.idea/
xcuserdata/
```

- [ ] **Step 2: 写 `LICENSE`（MIT）**

标准 MIT 文本，版权行：

```
Copyright (c) 2026 yanni4night
```

- [ ] **Step 3: 写 `AGENTS.md`（中文）**

至少包含：
- 项目是什么：macOS 菜单栏 Wi‑Fi 提醒应用（Objective‑C/AppKit，无第三方依赖）。
- 常用命令：`make build`、`make run`、`make test`、`make screenshots`、`make install`。
- 硬性约束：不得加入网络请求、定位权限、shell 调用或第三方依赖；SSID 只能经固定路径 `networksetup` 读取。
- 代码约定：纯逻辑放 `CWDecision`/`CWConfigStore` 并配测试；UI 放对应 controller/view；界面中文。
- 文档索引：`README.md`、`README_EN.md`、`DEVELOP.md`、`docs/superpowers/`。

- [ ] **Step 4: 提交**

```bash
git add .gitignore LICENSE AGENTS.md
git commit -m "docs: add license, agent guide and ignore rules"
```

---

### Task 10: 用户与开发文档（README、README_EN、DEVELOP）

**Files:**
- Create: `README.md`
- Create: `README_EN.md`
- Create: `DEVELOP.md`

**Interfaces:**
- Consumes: Task 8 的 `docs/images/*.png`；Task 9 的 `LICENSE`；最终功能与配置模型。
- Produces: 面向用户的中英双语说明与中文开发文档。

- [ ] **Step 1: 写 `README.md`（中文，用户向）**

必须包含：
- 名称 `WiFi Sentry` / 显示名 `WiFi 哨兵`，一句话简介。
- 截图：至少引用 `docs/images/banner-red.png`、`card-amber.png`、`border-green.png`，使用相对路径与替代文本；不得出现真实网络名。
- 功能：三种常驻警告样式、每网络文案与色调、文案库与 `{WIFI_NAME}`、精确匹配、菜单栏状态、登录项。
- 系统要求与安装：macOS 13+；`make build` / `make run` / `make install`；通用二进制说明（Intel + Apple Silicon）。
- 使用说明：添加受监控网络、编辑文案、选择色调、切换样式、登录项批准。
- 隐私与安全：不联网、不定位、不读屏幕/键盘、不用 shell、配置权限；引用 CoreWLAN 未绑定 UDP 套接字的说明。
- 已知限制：仅视觉提醒、退出即失效、ad-hoc 签名、视觉验收未完成等。
- 许可证（MIT）与指向 `README_EN.md`、`DEVELOP.md`。

- [ ] **Step 2: 写 `README_EN.md`（英文，用户向）**

与中文版同结构与同图片，英文撰写。

- [ ] **Step 3: 写 `DEVELOP.md`（中文，开发向）**

必须包含：
- 架构与文件职责表（每个 `src/` 文件一行）。
- 配置 v2 JSON 模型与迁移/清洗规则。
- 构建：`ARCHS`、通用二进制、`lipo` 检查。
- 测试：测试运行器、测试清单、如何新增测试。
- 截图：`make screenshots` 与虚构数据约定。
- 代码风格与提交约定。
- `docs/superpowers/specs` 与 `plans` 的索引（v1 与 v2）。

- [ ] **Step 4: 检查链接与图片**

Run: `grep -o 'docs/images/[a-z-]*\.png' README.md README_EN.md | sort -u; ls docs/images/`
Expected: README 引用的每个文件都存在。

- [ ] **Step 5: 提交**

```bash
git add README.md README_EN.md DEVELOP.md
git commit -m "docs: add bilingual user READMEs and developer guide"
```

---

### Task 11: 最终验收

**Files:**
- Modify: 仅在验收发现问题时修复对应文件。

**Interfaces:**
- Consumes: 全部前序任务。
- Produces: 可交付的分支；随后由控制者重命名目录。

- [ ] **Step 1: 干净构建与双架构检查**

```bash
make clean
make build
lipo -info "dist/WiFiSentry.app/Contents/MacOS/WiFiSentry"
```

Expected: 构建零警告；`Architectures in the fat file: ... are: x86_64 arm64`。

- [ ] **Step 2: 全量测试**

Run: `make test`
Expected: `ALL TESTS PASSED`。

- [ ] **Step 3: 安全审计**

```bash
open dist/WiFiSentry.app
sleep 3
PID=$(pgrep -x WiFiSentry)
lsof -a -p "$PID" -i
grep -rnE "NSURLSession|NSURLConnection|CFHTTP|NWConnection|WebSocket|/bin/sh|system\(|popen" src tests tools || true
codesign -dv dist/WiFiSentry.app
plutil -p dist/WiFiSentry.app/Contents/Info.plist
killall WiFiSentry
```

Expected：`lsof` 最多只有 CoreWLAN 的未绑定 `UDP *:*`（无对端，README 已说明）；`grep` 无匹配；签名有效；Info.plist 含 `LSUIElement = true`，无定位/麦克风/相机用途键；无 TCC 弹窗。

- [ ] **Step 4: 配置迁移与截图复查**

```bash
CONFIG_DIR="$HOME/Library/Application Support/WiFiSentry"
mkdir -p "$CONFIG_DIR"
if [ -f "$CONFIG_DIR/config.json" ]; then cp "$CONFIG_DIR/config.json" "$CONFIG_DIR/config.json.bak-v2test"; fi
cat > "$CONFIG_DIR/config.json" <<'EOF'
{"version":1,"networks":["Studio-WiFi"],"mode":"banner","message":"旧文案"}
EOF
chmod 600 "$CONFIG_DIR/config.json"
open dist/WiFiSentry.app; sleep 2; killall WiFiSentry
cat "$CONFIG_DIR/config.json"
if [ -f "$CONFIG_DIR/config.json.bak-v2test" ]; then
  mv "$CONFIG_DIR/config.json.bak-v2test" "$CONFIG_DIR/config.json"
else
  rm -f "$CONFIG_DIR/config.json"
fi
```

Expected: 迁移后文件包含 `"version" : 2`（等价格式即可）、网络 `Studio-WiFi` 保留、`mode` 为 `banner`、文案为默认文案。测试配置随后被恢复或删除，绝不影响已有真实配置。

同时人工检查 `docs/images/` 六张图不含真实信息。

- [ ] **Step 5: 人工验收清单（记录结果）**

1. 菜单栏图标与菜单外观。
2. 三种警告样式 × 至少两种色调的实际外观与可读性。
3. 全屏应用、Mission Control、切换桌面时仍显示。
4. 点击穿透。
5. 多显示器每屏一份。
6. 切换网络/关闭 Wi‑Fi 后约 2 秒消失。
7. 登录项批准流程。
8. 首次启动无权限弹窗。

无法由代理完成的项目如实记录为“待人工”。

- [ ] **Step 6: 提交**

```bash
git add -A
git commit -m "chore: final v2 acceptance fixes"   # 仅在有改动时提交
```

- [ ] **Step 7: 目录更名（控制者执行）**

所有任务完成后，由控制者从父目录执行：

```bash
mv corp-wifi-warn wifi-sentry
```

并将会话工作目录切换到 `$HOME/workspace/wifi-sentry`。分支已为 `feature/wifi-sentry`。
