#import "SGManagerViewController.h"
#import "SGImportViewController.h"
#import "SGTheme.h"
#import "Core/SGKeychainStore.h"
#import "Core/SGAuthContextReader.h"
#import "Core/SGTOTPGenerator.h"
#import "Core/SGTokenModel.h"

@interface SGAccountCell : UITableViewCell
@property (nonatomic, strong) UIView *indicatorBar;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *loginBadge;
@property (nonatomic, strong) UILabel *steamIDLabel;
@property (nonatomic, strong) UILabel *codeLabel;
@end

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

@interface SGManagerViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, copy) NSArray<SGTokenModel *> *tokens;
@property (nonatomic, assign) NSInteger selectedIndex;
@property (nonatomic, assign) BOOL revocationRevealed;
@property (nonatomic, strong, nullable) SGAuthContextInfo *authContext;

@property (nonatomic, strong) UIView *emptyStateView;

@property (nonatomic, strong) UIView *heroCard;
@property (nonatomic, strong) UILabel *heroAccountLabel;
@property (nonatomic, strong) UILabel *heroLoginBadge;
@property (nonatomic, strong) UILabel *heroSteamIDLabel;
@property (nonatomic, strong) UIButton *heroCodeButton;
@property (nonatomic, strong) UIProgressView *heroProgressBar;
@property (nonatomic, strong) UILabel *heroCountdownLabel;
@property (nonatomic, strong) UILabel *heroRevocationLabel;
@property (nonatomic, strong) UIButton *revealRevocationButton;

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong, nullable) NSTimer *refreshTimer;

@end

@implementation SGManagerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"令牌管理";
    self.view.backgroundColor = [SGTheme backgroundColor];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    if (self.navigationController) {
        [SGTheme applyDarkNavigationBar:self.navigationController.navigationBar];
    }

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(didTapClose)];

    UIBarButtonItem *addItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                             target:self
                                                                             action:@selector(didTapImport)];
    UIBarButtonItem *moreItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"]
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(didTapMore)];
    self.navigationItem.rightBarButtonItems = @[moreItem, addItem];

    self.tokens = @[];
    self.selectedIndex = 0;
    self.authContext = [SGAuthContextReader readCurrentAuthContext];

    [self setupUI];
    [self reloadTokens];
    [self startTimer];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.refreshTimer invalidate];
    self.refreshTimer = nil;
}

- (void)dealloc {
    [self.refreshTimer invalidate];
}

#pragma mark - UI Setup

- (void)setupUI {
    // 1. 当前令牌主卡片
    self.heroCard = [[UIView alloc] init];
    self.heroCard.backgroundColor = [SGTheme cardBackgroundColor];
    self.heroCard.layer.cornerRadius = 14;
    self.heroCard.layer.borderWidth = 1;
    self.heroCard.layer.borderColor = [SGTheme separatorColor].CGColor;
    self.heroCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.heroCard];

    self.heroAccountLabel = [[UILabel alloc] init];
    self.heroAccountLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
    self.heroAccountLabel.textColor = [SGTheme primaryTextColor];
    self.heroAccountLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.heroLoginBadge = [[UILabel alloc] init];
    self.heroLoginBadge.text = @" 当前登录 ";
    self.heroLoginBadge.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    self.heroLoginBadge.textColor = [SGTheme accentColor];
    self.heroLoginBadge.backgroundColor = [[SGTheme accentColor] colorWithAlphaComponent:0.16];
    self.heroLoginBadge.layer.cornerRadius = 4;
    self.heroLoginBadge.clipsToBounds = YES;
    self.heroLoginBadge.translatesAutoresizingMaskIntoConstraints = NO;

    self.heroSteamIDLabel = [[UILabel alloc] init];
    self.heroSteamIDLabel.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
    self.heroSteamIDLabel.textColor = [SGTheme secondaryTextColor];
    self.heroSteamIDLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.heroCodeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.heroCodeButton.backgroundColor = [SGTheme elevatedBackgroundColor];
    self.heroCodeButton.layer.cornerRadius = 10;
    self.heroCodeButton.titleLabel.font = [UIFont monospacedSystemFontOfSize:38 weight:UIFontWeightBold];
    [self.heroCodeButton setTitleColor:[SGTheme accentColor] forState:UIControlStateNormal];
    self.heroCodeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroCodeButton addTarget:self action:@selector(didTapCopyCode) forControlEvents:UIControlEventTouchUpInside];

    self.heroProgressBar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.heroProgressBar.progressTintColor = [SGTheme accentColor];
    self.heroProgressBar.trackTintColor = [SGTheme elevatedBackgroundColor];
    self.heroProgressBar.translatesAutoresizingMaskIntoConstraints = NO;

    self.heroCountdownLabel = [[UILabel alloc] init];
    self.heroCountdownLabel.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
    self.heroCountdownLabel.textColor = [SGTheme secondaryTextColor];
    self.heroCountdownLabel.textAlignment = NSTextAlignmentRight;
    self.heroCountdownLabel.translatesAutoresizingMaskIntoConstraints = NO;

    // 撤销码行
    UIView *revRow = [[UIView alloc] init];
    revRow.translatesAutoresizingMaskIntoConstraints = NO;

    self.heroRevocationLabel = [[UILabel alloc] init];
    self.heroRevocationLabel.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightMedium];
    self.heroRevocationLabel.textColor = [SGTheme secondaryTextColor];
    self.heroRevocationLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.revealRevocationButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.revealRevocationButton setTitle:@"显示" forState:UIControlStateNormal];
    self.revealRevocationButton.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    [self.revealRevocationButton setTitleColor:[SGTheme accentColor] forState:UIControlStateNormal];
    self.revealRevocationButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.revealRevocationButton addTarget:self action:@selector(didTapToggleRevocation) forControlEvents:UIControlEventTouchUpInside];

    UIButton *copyRevBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [copyRevBtn setTitle:@"复制" forState:UIControlStateNormal];
    copyRevBtn.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    [copyRevBtn setTitleColor:[SGTheme accentColor] forState:UIControlStateNormal];
    copyRevBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [copyRevBtn addTarget:self action:@selector(didTapCopyRevocation) forControlEvents:UIControlEventTouchUpInside];

    [revRow addSubview:self.heroRevocationLabel];
    [revRow addSubview:self.revealRevocationButton];
    [revRow addSubview:copyRevBtn];

    // 快捷操作行
    UIStackView *actionBar = [[UIStackView alloc] init];
    actionBar.axis = UILayoutConstraintAxisHorizontal;
    actionBar.spacing = 8;
    actionBar.distribution = UIStackViewDistributionFillEqually;
    actionBar.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *exportFileBtn = [self makeCardButton:@"导出 .maFile" color:[SGTheme primaryTextColor] action:@selector(didTapExportMaFile)];
    UIButton *copyJSONBtn = [self makeCardButton:@"复制 JSON" color:[SGTheme primaryTextColor] action:@selector(didTapCopyMaFileJSON)];
    UIButton *deleteBtn = [self makeCardButton:@"删除" color:[SGTheme dangerColor] action:@selector(didTapDeleteSelected)];

    [actionBar addArrangedSubview:exportFileBtn];
    [actionBar addArrangedSubview:copyJSONBtn];
    [actionBar addArrangedSubview:deleteBtn];

    [self.heroCard addSubview:self.heroAccountLabel];
    [self.heroCard addSubview:self.heroLoginBadge];
    [self.heroCard addSubview:self.heroSteamIDLabel];
    [self.heroCard addSubview:self.heroCodeButton];
    [self.heroCard addSubview:self.heroProgressBar];
    [self.heroCard addSubview:self.heroCountdownLabel];
    [self.heroCard addSubview:revRow];
    [self.heroCard addSubview:actionBar];

    // 2. 多账号切换列表
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.backgroundColor = [SGTheme backgroundColor];
    self.tableView.separatorColor = [SGTheme separatorColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tableView registerClass:[SGAccountCell class] forCellReuseIdentifier:@"SGAccountCell"];
    [self.view addSubview:self.tableView];

    // 3. 空状态
    self.emptyStateView = [[UIView alloc] init];
    self.emptyStateView.translatesAutoresizingMaskIntoConstraints = NO;
    self.emptyStateView.hidden = YES;
    [self.view addSubview:self.emptyStateView];

    UILabel *emptyLabel = [[UILabel alloc] init];
    emptyLabel.text = @"暂无令牌";
    emptyLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    emptyLabel.textColor = [SGTheme secondaryTextColor];
    emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *emptyImportBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [emptyImportBtn setTitle:@"导入令牌" forState:UIControlStateNormal];
    [emptyImportBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    emptyImportBtn.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    emptyImportBtn.backgroundColor = [SGTheme accentColor];
    emptyImportBtn.layer.cornerRadius = 10;
    emptyImportBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [emptyImportBtn addTarget:self action:@selector(didTapImport) forControlEvents:UIControlEventTouchUpInside];

    [self.emptyStateView addSubview:emptyLabel];
    [self.emptyStateView addSubview:emptyImportBtn];

    [NSLayoutConstraint activateConstraints:@[
        [self.heroCard.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:12],
        [self.heroCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.heroCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [self.heroAccountLabel.topAnchor constraintEqualToAnchor:self.heroCard.topAnchor constant:14],
        [self.heroAccountLabel.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:14],

        [self.heroLoginBadge.centerYAnchor constraintEqualToAnchor:self.heroAccountLabel.centerYAnchor],
        [self.heroLoginBadge.leadingAnchor constraintEqualToAnchor:self.heroAccountLabel.trailingAnchor constant:8],
        [self.heroLoginBadge.trailingAnchor constraintLessThanOrEqualToAnchor:self.heroCard.trailingAnchor constant:-14],

        [self.heroSteamIDLabel.topAnchor constraintEqualToAnchor:self.heroAccountLabel.bottomAnchor constant:2],
        [self.heroSteamIDLabel.leadingAnchor constraintEqualToAnchor:self.heroAccountLabel.leadingAnchor],

        [self.heroCodeButton.topAnchor constraintEqualToAnchor:self.heroSteamIDLabel.bottomAnchor constant:12],
        [self.heroCodeButton.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:14],
        [self.heroCodeButton.trailingAnchor constraintEqualToAnchor:self.heroCard.trailingAnchor constant:-14],
        [self.heroCodeButton.heightAnchor constraintEqualToConstant:66],

        [self.heroProgressBar.topAnchor constraintEqualToAnchor:self.heroCodeButton.bottomAnchor constant:10],
        [self.heroProgressBar.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:14],
        [self.heroProgressBar.trailingAnchor constraintEqualToAnchor:self.heroCountdownLabel.leadingAnchor constant:-10],
        [self.heroProgressBar.centerYAnchor constraintEqualToAnchor:self.heroCountdownLabel.centerYAnchor],

        [self.heroCountdownLabel.topAnchor constraintEqualToAnchor:self.heroCodeButton.bottomAnchor constant:6],
        [self.heroCountdownLabel.trailingAnchor constraintEqualToAnchor:self.heroCard.trailingAnchor constant:-14],
        [self.heroCountdownLabel.widthAnchor constraintEqualToConstant:44],

        [revRow.topAnchor constraintEqualToAnchor:self.heroCountdownLabel.bottomAnchor constant:10],
        [revRow.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:14],
        [revRow.trailingAnchor constraintEqualToAnchor:self.heroCard.trailingAnchor constant:-14],
        [revRow.heightAnchor constraintEqualToConstant:28],

        [self.heroRevocationLabel.leadingAnchor constraintEqualToAnchor:revRow.leadingAnchor],
        [self.heroRevocationLabel.centerYAnchor constraintEqualToAnchor:revRow.centerYAnchor],

        [copyRevBtn.trailingAnchor constraintEqualToAnchor:revRow.trailingAnchor],
        [copyRevBtn.centerYAnchor constraintEqualToAnchor:revRow.centerYAnchor],

        [self.revealRevocationButton.trailingAnchor constraintEqualToAnchor:copyRevBtn.leadingAnchor constant:-14],
        [self.revealRevocationButton.centerYAnchor constraintEqualToAnchor:revRow.centerYAnchor],

        [actionBar.topAnchor constraintEqualToAnchor:revRow.bottomAnchor constant:10],
        [actionBar.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:14],
        [actionBar.trailingAnchor constraintEqualToAnchor:self.heroCard.trailingAnchor constant:-14],
        [actionBar.bottomAnchor constraintEqualToAnchor:self.heroCard.bottomAnchor constant:-14],
        [actionBar.heightAnchor constraintEqualToConstant:36],

        [self.tableView.topAnchor constraintEqualToAnchor:self.heroCard.bottomAnchor constant:8],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.emptyStateView.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.emptyStateView.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [emptyLabel.topAnchor constraintEqualToAnchor:self.emptyStateView.topAnchor],
        [emptyLabel.centerXAnchor constraintEqualToAnchor:self.emptyStateView.centerXAnchor],
        [emptyImportBtn.topAnchor constraintEqualToAnchor:emptyLabel.bottomAnchor constant:16],
        [emptyImportBtn.centerXAnchor constraintEqualToAnchor:self.emptyStateView.centerXAnchor],
        [emptyImportBtn.widthAnchor constraintEqualToConstant:140],
        [emptyImportBtn.heightAnchor constraintEqualToConstant:42],
        [emptyImportBtn.bottomAnchor constraintEqualToAnchor:self.emptyStateView.bottomAnchor]
    ]];
}

- (UIButton *)makeCardButton:(NSString *)title color:(UIColor *)color action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:color forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    btn.backgroundColor = [SGTheme elevatedBackgroundColor];
    btn.layer.cornerRadius = 8;
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

#pragma mark - Data & Refresh

- (void)reloadTokens {
    NSError *error = nil;
    NSArray<SGTokenModel *> *loaded = [[SGKeychainStore sharedStore] loadAllTokensWithError:&error];
    if (error) {
        [SGTheme showToast:error.localizedDescription inView:self.view];
        return;
    }

    // 将当前登录账号排在首位
    NSString *currentSID = self.authContext.steamID;
    if (currentSID.length > 0 && loaded.count > 1) {
        NSMutableArray<SGTokenModel *> *sorted = [loaded mutableCopy];
        NSUInteger idx = [sorted indexOfObjectPassingTest:^BOOL(SGTokenModel *obj, NSUInteger i, BOOL *stop) {
            return [obj.steamID isEqualToString:currentSID];
        }];
        if (idx != NSNotFound && idx != 0) {
            SGTokenModel *current = sorted[idx];
            [sorted removeObjectAtIndex:idx];
            [sorted insertObject:current atIndex:0];
        }
        self.tokens = sorted;
    } else {
        self.tokens = loaded ?: @[];
    }

    if (self.selectedIndex >= (NSInteger)self.tokens.count) {
        self.selectedIndex = MAX(0, (NSInteger)self.tokens.count - 1);
    }
    self.revocationRevealed = NO;

    BOOL isEmpty = (self.tokens.count == 0);
    self.emptyStateView.hidden = !isEmpty;
    self.heroCard.hidden = isEmpty;
    self.tableView.hidden = isEmpty;

    [self updateCodesAndHero];
    [self.tableView reloadData];
}

- (nullable SGTokenModel *)selectedToken {
    if (self.selectedIndex >= 0 && self.selectedIndex < (NSInteger)self.tokens.count) {
        return self.tokens[self.selectedIndex];
    }
    return nil;
}

- (BOOL)isCurrentLoginToken:(SGTokenModel *)token {
    if (self.authContext.steamID.length > 0 && [token.steamID isEqualToString:self.authContext.steamID]) {
        return YES;
    }
    if (self.authContext.accountName.length > 0 && [token.accountName caseInsensitiveCompare:self.authContext.accountName] == NSOrderedSame) {
        return YES;
    }
    return NO;
}

- (void)startTimer {
    [self.refreshTimer invalidate];
    __weak typeof(self) weakSelf = self;
    self.refreshTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) {
        [weakSelf updateCodesAndHero];
    }];
}

- (void)updateCodesAndHero {
    SGTokenModel *token = [self selectedToken];
    if (!token) return;

    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    NSTimeInterval rem = [SGTOTPGenerator remainingSecondsAtTimestamp:now];

    self.heroAccountLabel.text = token.accountName.length > 0 ? token.accountName : token.steamID;
    self.heroLoginBadge.hidden = ![self isCurrentLoginToken:token];
    self.heroSteamIDLabel.text = token.steamID;

    NSString *code = [SGTOTPGenerator generateCodeForSharedSecret:token.sharedSecret atTimestamp:now] ?: @"-----";
    [UIView performWithoutAnimation:^{
        [self.heroCodeButton setTitle:code forState:UIControlStateNormal];
        [self.heroCodeButton layoutIfNeeded];
    }];

    self.heroProgressBar.progress = (float)(rem / 30.0);
    self.heroCountdownLabel.text = [NSString stringWithFormat:@"%.0fs", ceil(rem)];

    NSString *revText = self.revocationRevealed
        ? (token.revocationCode.length > 0 ? token.revocationCode : @"无")
        : [token maskedRevocationCode];
    self.heroRevocationLabel.text = [NSString stringWithFormat:@"恢复码  %@", revText];
    [self.revealRevocationButton setTitle:(self.revocationRevealed ? @"隐藏" : @"显示") forState:UIControlStateNormal];

    // 同步刷新可见 cell 的验证码
    for (NSIndexPath *ip in self.tableView.indexPathsForVisibleRows) {
        if (ip.row < (NSInteger)self.tokens.count) {
            SGAccountCell *cell = (SGAccountCell *)[self.tableView cellForRowAtIndexPath:ip];
            SGTokenModel *rowToken = self.tokens[ip.row];
            cell.codeLabel.text = [SGTOTPGenerator generateCodeForSharedSecret:rowToken.sharedSecret atTimestamp:now] ?: @"-----";
        }
    }
}

#pragma mark - Actions

- (void)didTapClose {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)didTapImport {
    SGImportViewController *vc = [[SGImportViewController alloc] init];
    __weak typeof(self) weakSelf = self;
    vc.onImportCompleted = ^(NSUInteger importedCount) {
        [weakSelf reloadTokens];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [SGTheme applyDarkNavigationBar:nav.navigationBar];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)didTapMore {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];

    [sheet addAction:[UIAlertAction actionWithTitle:@"导出 iOS 整包 JSON 文件" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self exportIOSBundleAsFile:YES];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"复制 iOS 整包 JSON" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self exportIOSBundleAsFile:NO];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];

    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItems.firstObject;
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)didTapCopyCode {
    SGTokenModel *token = [self selectedToken];
    if (!token) return;
    NSString *code = [SGTOTPGenerator generateCurrentCodeForSharedSecret:token.sharedSecret];
    if (code.length > 0) {
        [UIPasteboard generalPasteboard].string = code;
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [haptic impactOccurred];
        [SGTheme showToast:[NSString stringWithFormat:@"已复制 %@", code] inView:self.view];
    }
}

- (void)didTapToggleRevocation {
    self.revocationRevealed = !self.revocationRevealed;
    [self updateCodesAndHero];
}

- (void)didTapCopyRevocation {
    SGTokenModel *token = [self selectedToken];
    if (!token || token.revocationCode.length == 0) {
        [SGTheme showToast:@"无恢复码" inView:self.view];
        return;
    }
    [UIPasteboard generalPasteboard].string = token.revocationCode;
    [SGTheme showToast:@"恢复码已复制" inView:self.view];
}

- (void)didTapExportMaFile {
    SGTokenModel *token = [self selectedToken];
    if (!token) return;
    NSError *err = nil;
    NSString *json = [token toMaFileJSONStringWithError:&err];
    if (!json) {
        [SGTheme showToast:err.localizedDescription ?: @"导出失败" inView:self.view];
        return;
    }
    NSString *filename = [NSString stringWithFormat:@"%@.maFile", token.steamID.length > 0 ? token.steamID : @"steamguard"];
    [self shareText:json asTempFilename:filename];
}

- (void)didTapCopyMaFileJSON {
    SGTokenModel *token = [self selectedToken];
    if (!token) return;
    NSError *err = nil;
    NSString *json = [token toMaFileJSONStringWithError:&err];
    if (!json) {
        [SGTheme showToast:err.localizedDescription ?: @"生成失败" inView:self.view];
        return;
    }
    [UIPasteboard generalPasteboard].string = json;
    [SGTheme showToast:@"已复制 .maFile JSON" inView:self.view];
}

- (void)exportIOSBundleAsFile:(BOOL)asFile {
    NSError *err = nil;
    NSString *json = [[SGKeychainStore sharedStore] exportPrettyIOSBundleJSONWithError:&err];
    if (!json) {
        [SGTheme showToast:err.localizedDescription ?: @"导出失败" inView:self.view];
        return;
    }
    if (asFile) {
        [self shareText:json asTempFilename:@"SteamGuard_iOS_Backup.json"];
    } else {
        [UIPasteboard generalPasteboard].string = json;
        [SGTheme showToast:@"已复制整包 JSON" inView:self.view];
    }
}

- (void)shareText:(NSString *)text asTempFilename:(NSString *)filename {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:filename];
    NSError *writeErr = nil;
    BOOL ok = [text writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&writeErr];
    if (!ok) {
        [SGTheme showToast:@"创建临时文件失败" inView:self.view];
        return;
    }
    NSURL *fileURL = [NSURL fileURLWithPath:path];
    UIActivityViewController *activityVC = [[UIActivityViewController alloc] initWithActivityItems:@[fileURL] applicationActivities:nil];
    if (activityVC.popoverPresentationController) {
        activityVC.popoverPresentationController.sourceView = self.heroCard;
        activityVC.popoverPresentationController.sourceRect = self.heroCard.bounds;
    }
    [self presentViewController:activityVC animated:YES completion:nil];
}

- (void)didTapDeleteSelected {
    SGTokenModel *token = [self selectedToken];
    if (!token) return;

    NSString *msg = [NSString stringWithFormat:@"确认删除 %@ (%@)？删除前请确保已备份。", token.accountName, token.steamID];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"删除令牌" message:msg preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        NSError *err = nil;
        if ([[SGKeychainStore sharedStore] deleteTokenForSteamID:token.steamID error:&err]) {
            [self reloadTokens];
            [SGTheme showToast:@"已删除，重启 Steam 后生效" inView:self.view];
        } else {
            [SGTheme showToast:err.localizedDescription ?: @"删除失败" inView:self.view];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - UITableView

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.tokens.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return [NSString stringWithFormat:@"全部账号 (%lu)", (unsigned long)self.tokens.count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    SGAccountCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SGAccountCell" forIndexPath:indexPath];
    SGTokenModel *token = self.tokens[indexPath.row];
    BOOL selected = (indexPath.row == self.selectedIndex);

    cell.indicatorBar.hidden = !selected;
    cell.backgroundColor = selected ? [SGTheme elevatedBackgroundColor] : [SGTheme cardBackgroundColor];
    cell.nameLabel.text = token.accountName.length > 0 ? token.accountName : token.steamID;
    cell.loginBadge.hidden = ![self isCurrentLoginToken:token];
    cell.steamIDLabel.text = token.steamID;
    cell.codeLabel.text = [SGTOTPGenerator generateCurrentCodeForSharedSecret:token.sharedSecret] ?: @"-----";
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row == self.selectedIndex) return;
    self.selectedIndex = indexPath.row;
    self.revocationRevealed = NO;
    [self updateCodesAndHero];
    [self.tableView reloadData];
}

@end
