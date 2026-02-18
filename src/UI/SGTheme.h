#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SGTheme : NSObject

+ (UIColor *)backgroundColor;
+ (UIColor *)cardBackgroundColor;
+ (UIColor *)elevatedBackgroundColor;
+ (UIColor *)accentColor;
+ (UIColor *)successColor;
+ (UIColor *)warningColor;
+ (UIColor *)dangerColor;
+ (UIColor *)primaryTextColor;
+ (UIColor *)secondaryTextColor;
+ (UIColor *)separatorColor;

+ (void)applyDarkNavigationBar:(UINavigationBar *)navBar;
+ (void)showToast:(NSString *)message inView:(UIView *)view;

@end

NS_ASSUME_NONNULL_END
