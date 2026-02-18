#import "SGImportViewController.h"
#import "SGTheme.h"
#import "Core/SGTokenParser.h"
#import "Core/SGTOTPGenerator.h"
#import "Core/SGKeychainStore.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface SGImportViewController () <UIDocumentPickerDelegate, UITextViewDelegate, UITextFieldDelegate>

@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;

@property (nonatomic, strong) UILabel *fileBadgeLabel;
@property (nonatomic, strong) UITextView *jsonTextView;

@property (nonatomic, strong) UIStackView *manualFieldsStack;
@property (nonatomic, strong) UITextField *steamIDField;
@property (nonatomic, strong) UITextField *accountNameField;

@property (nonatomic, strong) UIView *previewCard;
@property (nonatomic, strong) UIStackView *previewStack;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *liveCodeLabel;
@property (nonatomic, strong) UIProgressView *countdownBar;
@property (nonatomic, strong) UILabel *countdownLabel;
@property (nonatomic, strong) UILabel *detailsLabel;

@property (nonatomic, strong) UIButton *confirmButton;

@property (nonatomic, copy, nullable) NSString *selectedFilename;
@property (nonatomic, strong, nullable) SGTokenParseResult *parseResult;
@property (nonatomic, strong, nullable) NSTimer *refreshTimer;

@end

@implementation SGImportViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"导入令牌";
    self.view.backgroundColor = [SGTheme backgroundColor];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"取消"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(didTapCancel)];

    [self setupUI];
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

- (void)setupUI {
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:self.scrollView];

    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 14;
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:self.contentStack];

    self.confirmButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.confirmButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.confirmButton setTitle:@"确认导入" forState:UIControlStateNormal];
    [self.confirmButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.confirmButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    self.confirmButton.backgroundColor = [SGTheme accentColor];
    self.confirmButton.layer.cornerRadius = 10;
    self.confirmButton.enabled = NO;
    self.confirmButton.alpha = 0.4;
    [self.confirmButton addTarget:self action:@selector(didTapConfirm) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.confirmButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.confirmButton.topAnchor constant:-12],

        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:16],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.trailingAnchor constant:-16],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-16],

        [self.confirmButton.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.confirmButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [self.confirmButton.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-14],
        [self.confirmButton.heightAnchor constraintEqualToConstant:48]
    ]];

    // 操作按钮行：选择文件 / 粘贴 / 清空
    UIStackView *actionRow = [[UIStackView alloc] init];
    actionRow.axis = UILayoutConstraintAxisHorizontal;
    actionRow.spacing = 10;
    actionRow.distribution = UIStackViewDistributionFillEqually;

    UIButton *fileBtn = [self makeActionButtonWithTitle:@"选择文件" action:@selector(didTapPickFile)];
    UIButton *pasteBtn = [self makeActionButtonWithTitle:@"粘贴内容" action:@selector(didTapPaste)];
    UIButton *clearBtn = [self makeActionButtonWithTitle:@"清空" action:@selector(didTapClear)];

    [actionRow addArrangedSubview:fileBtn];
    [actionRow addArrangedSubview:pasteBtn];
    [actionRow addArrangedSubview:clearBtn];
    [self.contentStack addArrangedSubview:actionRow];

    // 已选文件名提示
    self.fileBadgeLabel = [[UILabel alloc] init];
    self.fileBadgeLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    self.fileBadgeLabel.textColor = [SGTheme accentColor];
    self.fileBadgeLabel.hidden = YES;
    [self.contentStack addArrangedSubview:self.fileBadgeLabel];

    // JSON 文本输入区
    self.jsonTextView = [[UITextView alloc] init];
    self.jsonTextView.backgroundColor = [SGTheme cardBackgroundColor];
    self.jsonTextView.textColor = [SGTheme primaryTextColor];
    self.jsonTextView.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    self.jsonTextView.layer.cornerRadius = 10;
    self.jsonTextView.layer.borderWidth = 1;
    self.jsonTextView.layer.borderColor = [SGTheme separatorColor].CGColor;
    self.jsonTextView.textContainerInset = UIEdgeInsetsMake(10, 10, 10, 10);
    self.jsonTextView.autocorrectionType = UITextAutocorrectionTypeNo;
    self.jsonTextView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.jsonTextView.delegate = self;
    [self.jsonTextView.heightAnchor constraintEqualToConstant:130].active = YES;
    [self.contentStack addArrangedSubview:self.jsonTextView];

    // 缺失字段补填区
    self.manualFieldsStack = [[UIStackView alloc] init];
    self.manualFieldsStack.axis = UILayoutConstraintAxisVertical;
    self.manualFieldsStack.spacing = 10;
    self.manualFieldsStack.hidden = YES;

    self.steamIDField = [self makeTextFieldWithPlaceholder:@"补填 64 位 SteamID（如 7656119...）" keyboardType:UIKeyboardTypeNumberPad];
    self.accountNameField = [self makeTextFieldWithPlaceholder:@"补填账号名 (account_name)" keyboardType:UIKeyboardTypeASCIICapable];

    [self.manualFieldsStack addArrangedSubview:self.steamIDField];
    [self.manualFieldsStack addArrangedSubview:self.accountNameField];
    [self.contentStack addArrangedSubview:self.manualFieldsStack];

    // 实时校验预览卡片
    self.previewCard = [[UIView alloc] init];
    self.previewCard.backgroundColor = [SGTheme cardBackgroundColor];
    self.previewCard.layer.cornerRadius = 12;
    self.previewCard.layer.borderWidth = 1;
    self.previewCard.layer.borderColor = [SGTheme separatorColor].CGColor;
    self.previewCard.hidden = YES;

    self.previewStack = [[UIStackView alloc] init];
    self.previewStack.axis = UILayoutConstraintAxisVertical;
    self.previewStack.spacing = 8;
    self.previewStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.previewCard addSubview:self.previewStack];

    [NSLayoutConstraint activateConstraints:@[
        [self.previewStack.topAnchor constraintEqualToAnchor:self.previewCard.topAnchor constant:14],
        [self.previewStack.leadingAnchor constraintEqualToAnchor:self.previewCard.leadingAnchor constant:14],
        [self.previewStack.trailingAnchor constraintEqualToAnchor:self.previewCard.trailingAnchor constant:-14],
        [self.previewStack.bottomAnchor constraintEqualToAnchor:self.previewCard.bottomAnchor constant:-14]
    ]];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    self.statusLabel.numberOfLines = 0;

    self.liveCodeLabel = [[UILabel alloc] init];
    self.liveCodeLabel.font = [UIFont monospacedSystemFontOfSize:34 weight:UIFontWeightBold];
    self.liveCodeLabel.textColor = [SGTheme accentColor];
    self.liveCodeLabel.textAlignment = NSTextAlignmentCenter;

    self.countdownBar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.countdownBar.progressTintColor = [SGTheme accentColor];
    self.countdownBar.trackTintColor = [SGTheme elevatedBackgroundColor];

    self.countdownLabel = [[UILabel alloc] init];
    self.countdownLabel.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
    self.countdownLabel.textColor = [SGTheme secondaryTextColor];
    self.countdownLabel.textAlignment = NSTextAlignmentCenter;

    self.detailsLabel = [[UILabel alloc] init];
    self.detailsLabel.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    self.detailsLabel.textColor = [SGTheme secondaryTextColor];
    self.detailsLabel.numberOfLines = 0;

    [self.previewStack addArrangedSubview:self.statusLabel];
    [self.previewStack addArrangedSubview:self.liveCodeLabel];
    [self.previewStack addArrangedSubview:self.countdownBar];
    [self.previewStack addArrangedSubview:self.countdownLabel];
    [self.previewStack addArrangedSubview:self.detailsLabel];

    [self.contentStack addArrangedSubview:self.previewCard];
}

- (UIButton *)makeActionButtonWithTitle:(NSString *)title action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:[SGTheme primaryTextColor] forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    btn.backgroundColor = [SGTheme elevatedBackgroundColor];
    btn.layer.cornerRadius = 8;
    [btn.heightAnchor constraintEqualToConstant:38].active = YES;
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UITextField *)makeTextFieldWithPlaceholder:(NSString *)placeholder keyboardType:(UIKeyboardType)keyboardType {
    UITextField *tf = [[UITextField alloc] init];
    tf.backgroundColor = [SGTheme cardBackgroundColor];
    tf.textColor = [SGTheme primaryTextColor];
    tf.font = [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightRegular];
    tf.layer.cornerRadius = 8;
    tf.layer.borderWidth = 1;
    tf.layer.borderColor = [SGTheme separatorColor].CGColor;
    tf.keyboardType = keyboardType;
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)];
    tf.leftViewMode = UITextFieldViewModeAlways;
    tf.attributedPlaceholder = [[NSAttributedString alloc] initWithString:placeholder attributes:@{
        NSForegroundColorAttributeName: [SGTheme secondaryTextColor]
    }];
    tf.delegate = self;
    [tf addTarget:self action:@selector(manualFieldDidChange) forControlEvents:UIControlEventEditingChanged];
    [tf.heightAnchor constraintEqualToConstant:42].active = YES;
    return tf;
}

#pragma mark - Timer & Parsing

- (void)startTimer {
    [self.refreshTimer invalidate];
    __weak typeof(self) weakSelf = self;
    self.refreshTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) {
        [weakSelf updateLiveCodeDisplay];
    }];
}

- (void)reparseCurrentInput {
    NSString *text = self.jsonTextView.text ?: @"";
    if ([text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length == 0) {
        self.parseResult = nil;
        self.previewCard.hidden = YES;
        self.manualFieldsStack.hidden = YES;
        [self updateConfirmButtonEnabled:NO];
        return;
    }

    SGTokenParseResult *result = [SGTokenParser parseJSONString:text suggestedFilename:self.selectedFilename];

    // 如果是单账号，应用手动补填字段并重新校验
    if (result.items.count == 1) {
        SGTokenValidationResult *item = result.items.firstObject;
        NSString *manualSID = [self.steamIDField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *manualAcc = [self.accountNameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

        BOOL showManualSID = (item.needsSteamID || manualSID.length > 0);
        BOOL showManualAcc = (item.needsAccountName || manualAcc.length > 0);
        self.steamIDField.hidden = !showManualSID;
        self.accountNameField.hidden = !showManualAcc;
        self.manualFieldsStack.hidden = (!showManualSID && !showManualAcc);

        if (manualSID.length > 0 && item.token.steamID.length == 0) {
            item.token.steamID = manualSID;
        } else if (manualSID.length > 0 && item.needsSteamID) {
            item.token.steamID = manualSID;
        }
        if (manualAcc.length > 0 && item.token.accountName.length == 0) {
            item.token.accountName = manualAcc;
        }
        if (manualSID.length > 0 || manualAcc.length > 0) {
            result.items = @[[SGTokenParser validateToken:item.token]];
        }
    } else {
        self.manualFieldsStack.hidden = YES;
    }

    self.parseResult = result;
    [self updatePreviewUI];
}

- (void)updatePreviewUI {
    self.previewCard.hidden = NO;
    SGTokenParseResult *res = self.parseResult;
    if (!res) return;

    if (res.parseError.length > 0) {
        self.statusLabel.text = res.parseError;
        self.statusLabel.textColor = [SGTheme dangerColor];
        self.liveCodeLabel.hidden = YES;
        self.countdownBar.hidden = YES;
        self.countdownLabel.hidden = YES;
        self.detailsLabel.hidden = YES;
        [self updateConfirmButtonEnabled:NO];
        return;
    }

    BOOL allValid = (res.items.count > 0);
    for (SGTokenValidationResult *item in res.items) {
        if (!item.isValid) {
            allValid = NO;
            break;
        }
    }

    NSString *formatLabel = @"";
    switch (res.format) {
        case SGImportFormatIOSBundle: formatLabel = @"iOS 整包"; break;
        case SGImportFormatMaFile: formatLabel = @"SDA .maFile"; break;
        case SGImportFormatAndroidGuard: formatLabel = @"Android / Steamguard"; break;
        default: formatLabel = @"JSON"; break;
    }

    if (allValid) {
        self.statusLabel.text = [NSString stringWithFormat:@"校验通过 · %@（%lu 个账号）", formatLabel, (unsigned long)res.items.count];
        self.statusLabel.textColor = [SGTheme successColor];
    } else {
        self.statusLabel.text = [NSString stringWithFormat:@"校验未通过 · %@", formatLabel];
        self.statusLabel.textColor = [SGTheme dangerColor];
    }

    [self updateLiveCodeDisplay];
    [self updateConfirmButtonEnabled:allValid];
}

- (void)updateLiveCodeDisplay {
    SGTokenParseResult *res = self.parseResult;
    if (!res || res.parseError.length > 0 || res.items.count == 0) {
        return;
    }

    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    NSTimeInterval rem = [SGTOTPGenerator remainingSecondsAtTimestamp:now];

    if (res.items.count == 1) {
        SGTokenValidationResult *item = res.items.firstObject;
        NSString *code = item.sharedSecretValid ? [SGTOTPGenerator generateCodeForSharedSecret:item.token.sharedSecret atTimestamp:now] : nil;

        self.liveCodeLabel.hidden = (code == nil);
        self.countdownBar.hidden = (code == nil);
        self.countdownLabel.hidden = (code == nil);

        if (code) {
            self.liveCodeLabel.text = code;
            self.countdownBar.progress = (float)(rem / 30.0);
            self.countdownLabel.text = [NSString stringWithFormat:@"实时验证码 · 剩余 %.0f 秒", ceil(rem)];
        }

        NSMutableArray<NSString *> *lines = [NSMutableArray array];
        [lines addObject:[NSString stringWithFormat:@"账号：%@", item.token.accountName.length ? item.token.accountName : @"（缺失）"]];
        [lines addObject:[NSString stringWithFormat:@"SteamID：%@", item.token.steamID.length ? item.token.steamID : @"（缺失）"]];
        if (item.sharedSecretValid) {
            [lines addObject:@"Base64 密钥：合法"];
        }
        if (item.uriSecretChecked) {
            [lines addObject:item.uriSecretMatched ? @"URI Base32 核对：一致" : @"URI Base32 核对：不一致"];
        }
        for (NSString *err in item.errors) {
            [lines addObject:[NSString stringWithFormat:@"✗ %@", err]];
        }
        for (NSString *warn in item.warnings) {
            [lines addObject:[NSString stringWithFormat:@"! %@", warn]];
        }
        self.detailsLabel.hidden = NO;
        self.detailsLabel.text = [lines componentsJoinedByString:@"\n"];
    } else {
        // 多账号整包预览
        self.liveCodeLabel.hidden = YES;
        self.countdownBar.hidden = NO;
        self.countdownLabel.hidden = NO;
        self.countdownBar.progress = (float)(rem / 30.0);
        self.countdownLabel.text = [NSString stringWithFormat:@"剩余 %.0f 秒", ceil(rem)];

        NSMutableArray<NSString *> *lines = [NSMutableArray array];
        for (SGTokenValidationResult *item in res.items) {
            NSString *code = item.sharedSecretValid ? [SGTOTPGenerator generateCodeForSharedSecret:item.token.sharedSecret atTimestamp:now] : @"-----";
            NSString *mark = item.isValid ? @"✓" : @"✗";
            [lines addObject:[NSString stringWithFormat:@"%@ %@  [%@]  (%@)", mark, item.token.accountName, code, item.token.steamID]];
            for (NSString *err in item.errors) {
                [lines addObject:[NSString stringWithFormat:@"   %@", err]];
            }
        }
        self.detailsLabel.hidden = NO;
        self.detailsLabel.text = [lines componentsJoinedByString:@"\n"];
    }
}

- (void)updateConfirmButtonEnabled:(BOOL)enabled {
    self.confirmButton.enabled = enabled;
    self.confirmButton.alpha = enabled ? 1.0 : 0.4;
}

#pragma mark - Actions

- (void)didTapCancel {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)didTapPickFile {
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeItem] asCopy:YES];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)didTapPaste {
    NSString *clip = [UIPasteboard generalPasteboard].string;
    if (clip.length == 0) {
        [SGTheme showToast:@"剪贴板为空" inView:self.view];
        return;
    }
    self.selectedFilename = nil;
    self.fileBadgeLabel.hidden = YES;
    self.steamIDField.text = @"";
    self.accountNameField.text = @"";
    self.jsonTextView.text = clip;
    [self reparseCurrentInput];
}

- (void)didTapClear {
    self.selectedFilename = nil;
    self.fileBadgeLabel.hidden = YES;
    self.steamIDField.text = @"";
    self.accountNameField.text = @"";
    self.jsonTextView.text = @"";
    [self reparseCurrentInput];
}

- (void)manualFieldDidChange {
    [self reparseCurrentInput];
}

- (void)didTapConfirm {
    if (!self.parseResult || self.parseResult.items.count == 0) return;

    NSMutableArray<SGTokenModel *> *tokens = [NSMutableArray array];
    for (SGTokenValidationResult *item in self.parseResult.items) {
        if (!item.isValid) return;
        [tokens addObject:item.token];
    }

    NSError *error = nil;
    BOOL ok = [[SGKeychainStore sharedStore] upsertTokens:tokens error:&error];
    if (!ok) {
        UIAlertController *errAlert = [UIAlertController alertControllerWithTitle:@"写入失败"
                                                                          message:error.localizedDescription ?: @"未知错误"
                                                                   preferredStyle:UIAlertControllerStyleAlert];
        [errAlert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:errAlert animated:YES completion:nil];
        return;
    }

    if (self.onImportCompleted) {
        self.onImportCompleted(tokens.count);
    }

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"导入成功"
                                                                   message:@"已写入 Steam Keychain，需冷重启 Steam 生效。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"稍后重启" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self dismissViewControllerAnimated:YES completion:nil];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"立即退出 Steam" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        exit(0);
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - Delegates

- (void)textViewDidChange:(UITextView *)textView {
    [self reparseCurrentInput];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;

    BOOL accessed = [url startAccessingSecurityScopedResource];
    NSError *readError = nil;
    NSString *content = [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:&readError];
    if (accessed) {
        [url stopAccessingSecurityScopedResource];
    }

    if (readError || content.length == 0) {
        [SGTheme showToast:@"读取文件失败" inView:self.view];
        return;
    }

    self.selectedFilename = url.lastPathComponent;
    self.fileBadgeLabel.text = [NSString stringWithFormat:@"文件：%@", self.selectedFilename];
    self.fileBadgeLabel.hidden = NO;
    self.steamIDField.text = @"";
    self.accountNameField.text = @"";
    self.jsonTextView.text = content;
    [self reparseCurrentInput];
}

@end
