#import "SGTheme.h"

@implementation SGTheme

+ (UIColor *)backgroundColor {
    return [UIColor colorWithRed:0x1F/255.0 green:0x21/255.0 blue:0x27/255.0 alpha:1.0];
}

+ (UIColor *)cardBackgroundColor {
    return [UIColor colorWithRed:0x2A/255.0 green:0x2C/255.0 blue:0x34/255.0 alpha:1.0];
}

+ (UIColor *)elevatedBackgroundColor {
    return [UIColor colorWithRed:0x33/255.0 green:0x36/255.0 blue:0x40/255.0 alpha:1.0];
}

+ (UIColor *)accentColor {
    return [UIColor colorWithRed:0x1A/255.0 green:0x97/255.0 blue:0xFF/255.0 alpha:1.0];
}

+ (UIColor *)successColor {
    return [UIColor colorWithRed:0x5B/255.0 green:0xB9/255.0 blue:0x74/255.0 alpha:1.0];
}

+ (UIColor *)warningColor {
    return [UIColor colorWithRed:0xF2/255.0 green:0xB8/255.0 blue:0x4B/255.0 alpha:1.0];
}

+ (UIColor *)dangerColor {
    return [UIColor colorWithRed:0xE0/255.0 green:0x5A/255.0 blue:0x5A/255.0 alpha:1.0];
}

+ (UIColor *)primaryTextColor {
    return [UIColor colorWithWhite:0.95 alpha:1.0];
}

+ (UIColor *)secondaryTextColor {
    return [UIColor colorWithRed:0x8F/255.0 green:0x9E/255.0 blue:0xB2/255.0 alpha:1.0];
}

+ (UIColor *)separatorColor {
    return [UIColor colorWithRed:0x30/255.0 green:0x33/255.0 blue:0x3A/255.0 alpha:1.0];
}

+ (void)applyDarkNavigationBar:(UINavigationBar *)navBar {
    UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
    [appearance configureWithOpaqueBackground];
    appearance.backgroundColor = [self backgroundColor];
    appearance.shadowColor = [self separatorColor];
    appearance.titleTextAttributes = @{
        NSForegroundColorAttributeName: [self primaryTextColor]
    };
    navBar.standardAppearance = appearance;
    navBar.scrollEdgeAppearance = appearance;
    navBar.compactAppearance = appearance;
    navBar.tintColor = [self accentColor];
}

+ (void)showToast:(NSString *)message inView:(UIView *)view {
    if (!view || message.length == 0) return;

    UILabel *label = [[UILabel alloc] init];
    label.text = message;
    label.textColor = [UIColor whiteColor];
    label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;

    UIView *container = [[UIView alloc] init];
    container.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.92];
    container.layer.cornerRadius = 10;
    container.layer.borderWidth = 0.5;
    container.layer.borderColor = [self separatorColor].CGColor;
    container.translatesAutoresizingMaskIntoConstraints = NO;
    container.alpha = 0;

    label.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:label];
    [view addSubview:container];

    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:container.topAnchor constant:10],
        [label.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-10],
        [label.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:16],
        [label.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-16],
        [container.centerXAnchor constraintEqualToAnchor:view.centerXAnchor],
        [container.bottomAnchor constraintEqualToAnchor:view.safeAreaLayoutGuide.bottomAnchor constant:-28],
        [container.widthAnchor constraintLessThanOrEqualToAnchor:view.widthAnchor constant:-48]
    ]];

    [UIView animateWithDuration:0.2 animations:^{
        container.alpha = 1.0;
    } completion:^(BOOL finished) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [UIView animateWithDuration:0.25 animations:^{
                container.alpha = 0.0;
            } completion:^(BOOL f) {
                [container removeFromSuperview];
            }];
        });
    }];
}

@end
