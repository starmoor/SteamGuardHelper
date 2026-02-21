#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SGEntryInjector : NSObject

+ (instancetype)sharedInjector;

/// 弹出令牌管理主面板
- (void)presentManager;

@end

NS_ASSUME_NONNULL_END
