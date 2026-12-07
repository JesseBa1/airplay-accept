// airplay-accept.m — 自动接受 AirPlay 接收请求（通知驱动 + 连扫兜底）
//
// 原理：投屏请求到达时系统弹确认框（实测本机由 NotificationCenter 的
//       AXSystemDialog 呈现，按钮文案在 description 里）。本程序注册 AX 窗口
//       通知，窗口一出现立即扫描并按下「接受 / Accept」；随后 50/120/250/500/1000ms
//       连续补扫（防止窗口刚创建、按钮还没进 AX 树）。另有 0.5s 慢轮询兜底。
//
// 识别不依赖设备名：优先匹配本地化的接受按钮；NotificationCenter 里再要求
// 文字含 AirPlay 关键字，或存在成对的「拒绝」按钮且是系统对话框。
//
// 不注入系统进程、不改系统文件，只做真实的按钮点击。
//
// 编译：./build.sh
// 用法：./airplay-accept [--watch|--once] [--dry-run]
// 权限：系统设置 > 隐私与安全性 > 辅助功能 中勾选本程序。

#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>

// SDK 未导出这两个属性名，字符串是稳定的 AX 属性
static CFStringRef const kSheetsAttribute = CFSTR("AXSheets");
static CFStringRef const kWindowNumberAttribute = CFSTR("AXWindowNumber");

typedef struct {
    pid_t pid;
    AXUIElementRef app;
    AXObserverRef observer;
} TargetState;

static TargetState gTargets[3];
static NSMutableDictionary<NSString *, NSNumber *> *gRecent;   // 窗口 -> 上次点击时间
static NSTimeInterval gStartTime;
static NSUInteger gBurstGeneration = 0;
static BOOL gDryRun = NO;

static NSArray<NSString *> *TargetBundleIDs(void) {
    return @[
        @"com.apple.AirPlayUIAgent",        // 传统投屏确认框
        @"com.apple.controlcenter",         // 镜像菜单 / 接收会话
        @"com.apple.notificationcenterui"   // 实测本机确认框的真实宿主
    ];
}

static NSArray<NSString *> *AcceptTitles(void) {
    static NSArray<NSString *> *titles;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        titles = @[
            @"Accept", @"Accept Connection", @"Allow", @"Allow Connection",
            @"接受", @"接受连接", @"接受連線", @"允许", @"允许连接",
            @"允許", @"允許連線", @"同意", @"許可", @"承認", @"承認する",
            @"수락", @"허용", @"Annehmen", @"Accepter", @"Aceptar",
            @"Accetta", @"Accepteren", @"Aceitar", @"Принять",
            @"Prijať", @"Zaakceptuj", @"Kabul Et"
        ];
    });
    return titles;
}

static NSArray<NSString *> *DeclineTitles(void) {
    static NSArray<NSString *> *titles;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        titles = @[
            @"Decline", @"Decline Connection", @"Deny", @"Reject",
            @"拒绝", @"拒絕", @"拒绝连接", @"拒絕連線",
            @"拒否", @"거절", @"Ablehnen", @"Refuser", @"Rechazar",
            @"Rifiuta", @"Weigeren", @"Recusar", @"Отклонить"
        ];
    });
    return titles;
}

static id CopyAttr(AXUIElementRef el, CFStringRef attr) {
    CFTypeRef value = NULL;
    if (AXUIElementCopyAttributeValue(el, attr, &value) != kAXErrorSuccess || !value) {
        return nil;
    }
    return CFBridgingRelease(value);
}

static NSString *ElementTitle(AXUIElementRef el) {
    NSString *value = CopyAttr(el, kAXTitleAttribute);
    if (value.length) return value;
    value = CopyAttr(el, kAXDescriptionAttribute);
    if (value.length) return value;
    value = CopyAttr(el, kAXIdentifierAttribute);
    if (value.length) return value;
    value = CopyAttr(el, kAXValueAttribute);
    return value.length ? value : @"";
}

static BOOL MatchesAny(NSString *title, NSArray<NSString *> *candidates) {
    NSString *trimmed = [title stringByTrimmingCharactersInSet:
                         [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!trimmed.length) return NO;
    for (NSString *candidate in candidates) {
        if ([trimmed caseInsensitiveCompare:candidate] == NSOrderedSame) return YES;
    }
    return NO;
}

static BOOL IsAcceptTitle(NSString *title) {
    return MatchesAny(title, AcceptTitles());
}

static BOOL IsDeclineTitle(NSString *title) {
    return MatchesAny(title, DeclineTitles());
}

static BOOL ContainsAirPlayKeyword(NSString *text) {
    NSString *lower = text.lowercaseString;
    for (NSString *keyword in @[@"airplay", @"隔空播放", @"屏幕镜像", @"螢幕鏡像",
                                @"鏡像", @"镜像", @"mirroring", @"投屏"]) {
        if ([lower containsString:keyword]) return YES;
    }
    return NO;
}

static void CollectElements(AXUIElementRef el, int depth,
                            NSMutableArray<id> *buttons,
                            NSMutableArray<NSString *> *texts) {
    if (depth > 12) return;

    NSString *role = CopyAttr(el, kAXRoleAttribute);
    if ([role isEqualToString:(__bridge NSString *)kAXButtonRole]) {
        [buttons addObject:(__bridge id)el];
    } else if ([role isEqualToString:(__bridge NSString *)kAXStaticTextRole]) {
        NSString *value = CopyAttr(el, kAXValueAttribute);
        if (value.length) [texts addObject:value];
    }

    for (id child in CopyAttr(el, kAXChildrenAttribute)) {
        CollectElements((__bridge AXUIElementRef)child, depth + 1, buttons, texts);
    }
}

static NSString *WindowIdentity(AXUIElementRef win) {
    id number = CopyAttr(win, kWindowNumberAttribute);
    if (number) return [number description];
    return [@"t:" stringByAppendingString:ElementTitle(win)];
}

static void HandleWindow(AXUIElementRef win, NSString *appName,
                         BOOL allowDefaultButton, BOOL requireKeyword, BOOL dryRun) {
    NSMutableArray<id> *buttons = [NSMutableArray array];
    NSMutableArray<NSString *> *texts = [NSMutableArray array];

    CollectElements(win, 0, buttons, texts);
    for (id sheet in CopyAttr(win, kSheetsAttribute)) {
        CollectElements((__bridge AXUIElementRef)sheet, 0, buttons, texts);
    }
    if (buttons.count == 0) return;

    NSString *windowTitle = ElementTitle(win);
    NSString *subrole = CopyAttr(win, kAXSubroleAttribute) ?: @"";
    BOOL dialogLike = [subrole isEqualToString:(__bridge NSString *)kAXDialogSubrole]
                   || [subrole isEqualToString:(__bridge NSString *)kAXSystemDialogSubrole]
                   || [windowTitle.lowercaseString containsString:@"airplay"];

    AXUIElementRef target = NULL;
    NSString *targetTitle = nil;

    // 1) 优先按本地化的「接受」类标题精确匹配
    for (id button in buttons) {
        NSString *title = ElementTitle((__bridge AXUIElementRef)button);
        if (IsAcceptTitle(title)) {
            target = (__bridge AXUIElementRef)button;
            targetTitle = title;
            break;
        }
    }
    // 2) 退路：对话框默认按钮（「接受」就是默认按钮）
    if (!target && allowDefaultButton && dialogLike) {
        id defaultButton = CopyAttr(win, kAXDefaultButtonAttribute);
        if (defaultButton) {
            target = (__bridge AXUIElementRef)defaultButton;
            targetTitle = ElementTitle(target);
        }
    }
    if (!target || targetTitle.length == 0) return;

    id enabled = CopyAttr(target, kAXEnabledAttribute);
    if (enabled && ![enabled boolValue]) return;

    // 识别不依赖设备名/语言：文字里提到 AirPlay，或这是带「拒绝」按钮的系统确认框
    if (requireKeyword) {
        NSString *blob = [windowTitle stringByAppendingFormat:@" %@",
                          [texts componentsJoinedByString:@" "]];
        if (!ContainsAirPlayKeyword(blob)) {
            BOOL hasDecline = NO;
            for (id button in buttons) {
                if (IsDeclineTitle(ElementTitle((__bridge AXUIElementRef)button))) {
                    hasDecline = YES;
                    break;
                }
            }
            BOOL systemDialog = [subrole isEqualToString:(__bridge NSString *)kAXSystemDialogSubrole];
            if (!(hasDecline && systemDialog)) return;
        }
    }

    NSString *identity = WindowIdentity(win);
    NSString *key = [NSString stringWithFormat:@"%d|%@", getpid(), identity];

    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    NSNumber *last = gRecent[key];
    if (last && now - last.doubleValue < 2.0) return;   // 同一窗口 2 秒内不重复点

    NSString *summary = [texts componentsJoinedByString:@" / "];
    if (summary.length > 160) summary = [summary substringToIndex:160];

    printf("[+%6.3fs] %s 窗口=\"%s\" 按钮=\"%s\" 文字=\"%s\"\n",
           now - gStartTime, appName.UTF8String, windowTitle.UTF8String,
           targetTitle.UTF8String, summary.UTF8String);

    if (dryRun) {
        printf("           (dry-run，未点击)\n");
        return;
    }

    if (AXUIElementPerformAction(target, kAXPressAction) == kAXErrorSuccess) {
        printf("           -> 已点击\n");
        gRecent[key] = @(now);
        if (gRecent.count > 200) [gRecent removeAllObjects];
        return;
    }
    printf("           -> 点击失败，等下一次补扫重试\n");
}

static void ScanAll(void) {
    NSArray<NSString *> *bundleIDs = TargetBundleIDs();
    NSArray<NSString *> *windowAttrs = @[
        (__bridge NSString *)kAXWindowsAttribute,
        (__bridge NSString *)kAXFocusedWindowAttribute,
        (__bridge NSString *)kAXMainWindowAttribute
    ];

    for (NSUInteger i = 0; i < bundleIDs.count; i++) {
        TargetState *target = &gTargets[i];
        if (target->pid <= 0 || !target->app) continue;

        NSMutableArray<id> *windows = [NSMutableArray array];
        for (NSString *attr in windowAttrs) {
            id value = CopyAttr(target->app, (__bridge CFStringRef)attr);
            if (!value) continue;
            if ([value isKindOfClass:[NSArray class]]) {
                [windows addObjectsFromArray:value];
            } else {
                [windows addObject:value];
            }
        }
        for (id window in windows) {
            HandleWindow((__bridge AXUIElementRef)window, bundleIDs[i],
                         i == 0,          // 只有 AirPlayUIAgent 允许默认按钮兜底
                         i >= 2,          // NotificationCenter 必须含 AirPlay 关键字
                         gDryRun);
        }
    }
}

static void ScheduleBursts(void) {
    NSUInteger generation = ++gBurstGeneration;
    NSArray<NSNumber *> *delays = @[@0.0, @0.05, @0.12, @0.25, @0.5, @1.0];
    for (NSNumber *delay in delays) {
        int64_t ns = (int64_t)(delay.doubleValue * NSEC_PER_SEC);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, ns), dispatch_get_main_queue(), ^{
            if (generation != gBurstGeneration) return;   // 已被更新的通知取代
            ScanAll();
        });
    }
}

static void ObserverCallback(AXObserverRef observer, AXUIElementRef element,
                             CFStringRef notification, void *refcon) {
    (void)observer; (void)element; (void)notification; (void)refcon;
    ScheduleBursts();
}

static pid_t PidForBundle(NSString *bundleID) {
    for (NSRunningApplication *app in [[NSWorkspace sharedWorkspace] runningApplications]) {
        if ([app.bundleIdentifier isEqualToString:bundleID]) return app.processIdentifier;
    }
    return 0;
}

static void DetachTarget(int index) {
    TargetState *target = &gTargets[index];
    if (target->observer) {
        CFRunLoopRemoveSource(CFRunLoopGetMain(),
                              AXObserverGetRunLoopSource(target->observer),
                              kCFRunLoopDefaultMode);
        CFRelease(target->observer);
        target->observer = NULL;
    }
    if (target->app) {
        CFRelease(target->app);
        target->app = NULL;
    }
    target->pid = 0;
}

static void AttachTarget(int index, pid_t pid) {
    DetachTarget(index);
    TargetState *target = &gTargets[index];
    target->pid = pid;
    target->app = AXUIElementCreateApplication(pid);
    if (!target->app) {
        target->pid = 0;
        return;
    }

    if (AXObserverCreate(pid, ObserverCallback, &target->observer) == kAXErrorSuccess &&
        target->observer) {
        CFStringRef notifications[] = {
            kAXWindowCreatedNotification,
            kAXFocusedWindowChangedNotification,
            kAXApplicationActivatedNotification,
            kAXMainWindowChangedNotification
        };
        for (size_t i = 0; i < sizeof(notifications) / sizeof(notifications[0]); i++) {
            AXObserverAddNotification(target->observer, target->app, notifications[i], NULL);
        }
        CFRunLoopAddSource(CFRunLoopGetMain(),
                           AXObserverGetRunLoopSource(target->observer),
                           kCFRunLoopDefaultMode);
    }
}

static void SyncTargets(void) {
    NSArray<NSString *> *bundleIDs = TargetBundleIDs();
    for (NSUInteger i = 0; i < bundleIDs.count; i++) {
        pid_t pid = PidForBundle(bundleIDs[i]);
        if (pid == gTargets[i].pid) continue;
        DetachTarget(i);
        if (pid > 0) AttachTarget(i, pid);
    }
}

static void PrintUsage(const char *argv0) {
    printf("用法: %s [--watch] [--once] [--dry-run]\n"
           "  --watch     常驻自动接受（默认）\n"
           "  --once      只检查一次\n"
           "  --dry-run   只打印识别结果，不点击\n", argv0);
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        setbuf(stdout, NULL);   // launchd 重定向到文件时也要立即刷出
        gStartTime = [NSDate timeIntervalSinceReferenceDate];
        gRecent = [NSMutableDictionary dictionary];
        gDryRun = NO;

        BOOL once = NO;
        for (int i = 1; i < argc; i++) {
            if (!strcmp(argv[i], "-n") || !strcmp(argv[i], "--dry-run")) {
                gDryRun = YES;
            } else if (!strcmp(argv[i], "--once")) {
                once = YES;
            } else if (!strcmp(argv[i], "--watch") || !strcmp(argv[i], "-w")) {
                /* 默认就是常驻 */
            } else if (!strcmp(argv[i], "-h") || !strcmp(argv[i], "--help")) {
                PrintUsage(argv[0]);
                return 0;
            } else {
                PrintUsage(argv[0]);
                return 1;
            }
        }

        NSDictionary *options = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @YES};
        if (!AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options)) {
            fprintf(stderr,
                    "缺少「辅助功能」权限。\n"
                    "请到 系统设置 > 隐私与安全性 > 辅助功能，把本程序加进去并勾选。\n"
                    "等待授权（最多 120 秒）...\n");
            int waited = 0;
            while (!AXIsProcessTrusted() && waited < 120) {
                [NSThread sleepForTimeInterval:1.0];
                waited++;
            }
            if (!AXIsProcessTrusted()) {
                fprintf(stderr, "仍未授权，退出。\n");
                return 2;
            }
            printf("[airplay-accept] 权限已获得，继续。\n");
        }

        SyncTargets();

        NSNotificationCenter *workspaceCenter = [[NSWorkspace sharedWorkspace] notificationCenter];
        [workspaceCenter addObserverForName:NSWorkspaceDidLaunchApplicationNotification
                                     object:nil
                                      queue:[NSOperationQueue mainQueue]
                                 usingBlock:^(NSNotification *note) { (void)note;
            SyncTargets();
            ScheduleBursts();
        }];
        [workspaceCenter addObserverForName:NSWorkspaceDidTerminateApplicationNotification
                                     object:nil
                                      queue:[NSOperationQueue mainQueue]
                                 usingBlock:^(NSNotification *note) { (void)note;
            SyncTargets();
        }];

        [NSTimer scheduledTimerWithTimeInterval:0.5
                                         repeats:YES
                                           block:^(NSTimer *timer) { (void)timer;
            ScanAll();
        }];
        [NSTimer scheduledTimerWithTimeInterval:5.0
                                         repeats:YES
                                           block:^(NSTimer *timer) { (void)timer;
            SyncTargets();
        }];

        printf("[airplay-accept] 就绪（%s），监听 %s\n",
               gDryRun ? "dry-run" : "自动接受",
               "AirPlayUIAgent / ControlCenter / NotificationCenter");

        if (once) {
            ScanAll();
            return 0;
        }

        CFRunLoopRun();
    }
    return 0;
}
