#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SGImportViewController : UIViewController

@property (nonatomic, copy, nullable) void (^onImportCompleted)(NSUInteger importedCount);

@end

NS_ASSUME_NONNULL_END
