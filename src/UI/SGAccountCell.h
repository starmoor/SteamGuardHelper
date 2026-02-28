#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SGAccountCell : UITableViewCell

@property (nonatomic, strong) UIView *indicatorBar;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *loginBadge;
@property (nonatomic, strong) UILabel *steamIDLabel;
@property (nonatomic, strong) UILabel *codeLabel;

@end

NS_ASSUME_NONNULL_END
