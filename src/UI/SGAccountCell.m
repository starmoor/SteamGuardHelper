#import "SGAccountCell.h"
#import "SGTheme.h"

@implementation SGAccountCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [SGTheme cardBackgroundColor];
        self.selectionStyle = UITableViewCellSelectionStyleNone;

        _indicatorBar = [[UIView alloc] init];
        _indicatorBar.backgroundColor = [SGTheme accentColor];
        _indicatorBar.layer.cornerRadius = 2;
        _indicatorBar.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_indicatorBar];

        _nameLabel = [[UILabel alloc] init];
        _nameLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        _nameLabel.textColor = [SGTheme primaryTextColor];
        _nameLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_nameLabel];

        _loginBadge = [[UILabel alloc] init];
        _loginBadge.text = @" 当前登录 ";
        _loginBadge.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        _loginBadge.textColor = [SGTheme accentColor];
        _loginBadge.backgroundColor = [[SGTheme accentColor] colorWithAlphaComponent:0.16];
        _loginBadge.layer.cornerRadius = 4;
        _loginBadge.clipsToBounds = YES;
        _loginBadge.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_loginBadge];

        _steamIDLabel = [[UILabel alloc] init];
        _steamIDLabel.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightRegular];
        _steamIDLabel.textColor = [SGTheme secondaryTextColor];
        _steamIDLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_steamIDLabel];

        _codeLabel = [[UILabel alloc] init];
        _codeLabel.font = [UIFont monospacedSystemFontOfSize:18 weight:UIFontWeightBold];
        _codeLabel.textColor = [SGTheme accentColor];
        _codeLabel.textAlignment = NSTextAlignmentRight;
        _codeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_codeLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_indicatorBar.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:8],
            [_indicatorBar.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [_indicatorBar.widthAnchor constraintEqualToConstant:3],
            [_indicatorBar.heightAnchor constraintEqualToConstant:28],

            [_nameLabel.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:11],
            [_nameLabel.leadingAnchor constraintEqualToAnchor:_indicatorBar.trailingAnchor constant:10],

            [_loginBadge.centerYAnchor constraintEqualToAnchor:_nameLabel.centerYAnchor],
            [_loginBadge.leadingAnchor constraintEqualToAnchor:_nameLabel.trailingAnchor constant:6],
            [_loginBadge.trailingAnchor constraintLessThanOrEqualToAnchor:_codeLabel.leadingAnchor constant:-8],

            [_steamIDLabel.topAnchor constraintEqualToAnchor:_nameLabel.bottomAnchor constant:3],
            [_steamIDLabel.leadingAnchor constraintEqualToAnchor:_nameLabel.leadingAnchor],
            [_steamIDLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-11],

            [_codeLabel.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [_codeLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-14],
            [_codeLabel.widthAnchor constraintGreaterThanOrEqualToConstant:72]
        ]];
    }
    return self;
}

@end
