#import "SGEntryInjector.h"
#import "UI/SGManagerViewController.h"
#import "UI/SGTheme.h"
#import <objc/runtime.h>

static const void *kSGHeaderEntryInjectedKey = &kSGHeaderEntryInjectedKey;
static IMP gOrigRCTViewDidMoveToWindow = NULL;
static IMP gOrigRCTViewLayoutSubviews = NULL;

@implementation SGEntryInjector

+ (instancetype)sharedInjector {
    static SGEntryInjector *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SGEntryInjector alloc] init];
    });
    return instance;
}

- (void)start {
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applicationDidBecomeActive)
                                                 name:UIApplicationDidBecomeActiveNotification
                                               object:nil];
    dispatch_async(dispatch_get_main_queue(), ^{
        [self installHeaderBarHookIfNeeded];
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self installHeaderBarHookIfNeeded];
        [self scanWindowForGuardHeaderBar];
    });
}

- (void)applicationDidBecomeActive {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self installHeaderBarHookIfNeeded];
        [self scanWindowForGuardHeaderBar];
    });
}

- (void)scanViewRecursivelyForHeaderBar:(UIView *)view depth:(NSInteger)depth {
    if (!view || depth > 14) return;
    [self tryInjectEntryIntoGuardHeaderBar:view];
    for (UIView *sub in view.subviews) {
        [self scanViewRecursivelyForHeaderBar:sub depth:depth + 1];
    }
}

- (void)scanWindowForGuardHeaderBar {
    UIWindow *win = [self activeKeyWindow];
    if (win) {
        [self scanViewRecursivelyForHeaderBar:win depth:0];
    }
}

#pragma mark - Hook Steam 令牌页顶部导航栏实体入口

static void SG_RCTViewDidMoveToWindow(UIView *self, SEL _cmd) {
    if (gOrigRCTViewDidMoveToWindow) {
        ((void (*)(id, SEL))gOrigRCTViewDidMoveToWindow)(self, _cmd);
    }
    if (!self.window) {
        return;
    }
    __weak UIView *weakView = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *strongView = weakView;
        if (strongView && strongView.window) {
            [[SGEntryInjector sharedInjector] tryInjectEntryIntoGuardHeaderBar:strongView];
        }
    });
}

static void SG_RCTViewLayoutSubviews(UIView *self, SEL _cmd) {
    if (gOrigRCTViewLayoutSubviews) {
        ((void (*)(id, SEL))gOrigRCTViewLayoutSubviews)(self, _cmd);
    }
    UIButton *btn = objc_getAssociatedObject(self, kSGHeaderEntryInjectedKey);
    if (btn) {
        UIView *titleView = [[SGEntryInjector sharedInjector] findGuardHeaderTitleViewIn:self];
        btn.hidden = (titleView == nil);
    }
}

- (void)installHeaderBarHookIfNeeded {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class rctViewCls = NSClassFromString(@"RCTViewComponentView");
        if (!rctViewCls) {
            return;
        }
        Method mMove = class_getInstanceMethod(rctViewCls, @selector(didMoveToWindow));
        if (mMove) {
            gOrigRCTViewDidMoveToWindow = method_getImplementation(mMove);
            method_setImplementation(mMove, (IMP)SG_RCTViewDidMoveToWindow);
        }
        Method mLayout = class_getInstanceMethod(rctViewCls, @selector(layoutSubviews));
        if (mLayout) {
            gOrigRCTViewLayoutSubviews = method_getImplementation(mLayout);
            method_setImplementation(mLayout, (IMP)SG_RCTViewLayoutSubviews);
        }
    });
}

- (nullable UIView *)findGuardHeaderTitleViewIn:(UIView *)container {
    if (!container.window || container.hidden || container.alpha < 0.5) {
        return nil;
    }
    CGFloat w = container.bounds.size.width;
    CGFloat h = container.bounds.size.height;
    if (w < 280.0 || h < 64.0 || h > 150.0) {
        return nil;
    }

    // 必须是紧贴屏幕顶部的导航栏，排除页面内容区的通知/卡片视图
    CGRect winRect = [container convertRect:container.bounds toView:container.window];
    if (fabs(winRect.origin.y) > 2.0 || fabs(winRect.origin.x) > 2.0) {
        return nil;
    }

    for (UIView *sub in container.subviews) {
        if (sub.hidden || sub.alpha < 0.5) continue;
        NSString *lbl = sub.accessibilityLabel;
        if (lbl.length == 0) continue;
        NSString *upper = [lbl uppercaseString];
        if ([upper isEqualToString:@"STEAM 令牌"] || [upper isEqualToString:@"STEAM GUARD"]) {
            // 标题必须位于顶栏水平居中区域
            BOOL centered = fabs(CGRectGetMidX(sub.frame) - w / 2.0) < 40.0;
            BOOL validFrame = (sub.frame.origin.y >= 30.0 && sub.frame.size.height >= 16.0 && sub.frame.size.height <= 40.0);
            if (centered && validFrame) {
                return sub;
            }
        }
    }
    return nil;
}

- (void)tryInjectEntryIntoGuardHeaderBar:(UIView *)container {
    UIButton *existing = objc_getAssociatedObject(container, kSGHeaderEntryInjectedKey);
    UIView *titleView = [self findGuardHeaderTitleViewIn:container];
    if (existing) {
        existing.hidden = (titleView == nil);
        return;
    }
    if (!titleView) {
        return;
    }
    if (container.superview && [self findGuardHeaderTitleViewIn:container.superview] != nil) {
        return;
    }

    CGFloat rightEdge = container.bounds.size.width - 16.0;
    for (UIView *sub in container.subviews) {
        if (sub.frame.origin.x > container.bounds.size.width * 0.7 &&
            sub.frame.size.width >= 32.0 && sub.frame.size.width <= 48.0 &&
            sub.frame.size.height >= 32.0 && sub.frame.size.height <= 48.0) {
            rightEdge = MIN(rightEdge, sub.frame.origin.x - 10.0);
        }
    }

    CGFloat btnSize = 34.0;
    CGFloat btnX = rightEdge - btnSize;
    CGFloat btnY = round(CGRectGetMidY(titleView.frame) - btnSize / 2.0);

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.frame = CGRectMake(btnX, btnY, btnSize, btnSize);
    btn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    btn.backgroundColor = [UIColor colorWithRed:0x2A/255.0 green:0x2C/255.0 blue:0x34/255.0 alpha:1.0];
    btn.layer.cornerRadius = 8.0;
    btn.layer.borderWidth = 0.5;
    btn.layer.borderColor = [UIColor colorWithRed:0x3A/255.0 green:0x3E/255.0 blue:0x4A/255.0 alpha:1.0].CGColor;
    btn.tintColor = [UIColor colorWithRed:0x1A/255.0 green:0x97/255.0 blue:0xFF/255.0 alpha:1.0];

    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:15.0 weight:UIImageSymbolWeightMedium];
    UIImage *icon = [UIImage systemImageNamed:@"key.fill" withConfiguration:cfg];
    [btn setImage:icon forState:UIControlStateNormal];
    btn.accessibilityLabel = @"令牌管理";
    [btn addTarget:self action:@selector(presentManager) forControlEvents:UIControlEventTouchUpInside];

    [container addSubview:btn];
    objc_setAssociatedObject(container, kSGHeaderEntryInjectedKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

#pragma mark - Presentation

- (nullable UIWindow *)activeKeyWindow {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive) continue;
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        for (UIWindow *win in ws.windows) {
            if (win.isKeyWindow) {
                return win;
            }
        }
        if (ws.windows.firstObject) {
            return ws.windows.firstObject;
        }
    }
    return nil;
}

- (nullable UIViewController *)topMostViewControllerFrom:(UIViewController *)root {
    UIViewController *vc = root;
    while (vc.presentedViewController) {
        vc = vc.presentedViewController;
    }
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UIViewController *top = [(UINavigationController *)vc topViewController];
        if (top) return top;
    }
    if ([vc isKindOfClass:[UITabBarController class]]) {
        UIViewController *sel = [(UITabBarController *)vc selectedViewController];
        if (sel) return [self topMostViewControllerFrom:sel];
    }
    return vc;
}

- (void)presentManager {
    UIWindow *window = [self activeKeyWindow];
    if (!window || !window.rootViewController) return;

    UIViewController *presenter = [self topMostViewControllerFrom:window.rootViewController];
    if ([presenter isKindOfClass:[SGManagerViewController class]]) {
        return;
    }

    SGManagerViewController *managerVC = [[SGManagerViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:managerVC];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [SGTheme applyDarkNavigationBar:nav.navigationBar];
    [presenter presentViewController:nav animated:YES completion:nil];
}

@end

__attribute__((constructor))
static void SGHelperInit(void) {
    @autoreleasepool {
        [[SGEntryInjector sharedInjector] start];
    }
}
