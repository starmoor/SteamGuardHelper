#import "SGDiagnostics.h"
#import "SGKeychainStore.h"
#import "SGTokenModel.h"
#import <CoreFoundation/CoreFoundation.h>
#import <os/log.h>
#import <unistd.h>

NSString * const SGDiagNotificationDump = @"com.steamguard.helper.diag.dump";
NSString * const SGDiagNotificationOpenUI = @"com.steamguard.helper.ui.open";
NSString * const SGDiagSnapshotFilename = @"sghelper_diag.json";

static NSString * const kSGHelperVersion = @"0.1.0";

static os_log_t SGSharedOSLog(void) {
    static os_log_t log = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        log = os_log_create("com.steamguard.helper", "runtime");
    });
    return log;
}

void SGLogInfo(NSString *format, ...) {
    if (!format) return;
    va_list args;
    va_start(args, format);
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    os_log(SGSharedOSLog(), "[SGHelper] %{public}@", msg);
}

void SGLogError(NSString *format, ...) {
    if (!format) return;
    va_list args;
    va_start(args, format);
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    os_log_error(SGSharedOSLog(), "[SGHelper] ERROR: %{public}@", msg);
}

NSString *SGMaskSteamID(NSString * _Nullable steamID) {
    if (steamID.length == 0) {
        return @"";
    }
    if (steamID.length <= 11) {
        return @"***";
    }
    NSString *prefix = [steamID substringToIndex:7];
    NSString *suffix = [steamID substringFromIndex:steamID.length - 4];
    return [NSString stringWithFormat:@"%@******%@", prefix, suffix];
}

static NSString *SGISO8601String(NSDate * _Nullable date) {
    if (!date) return @"";
    static NSISO8601DateFormatter *formatter = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        formatter = [[NSISO8601DateFormatter alloc] init];
    });
    return [formatter stringFromDate:date] ?: @"";
}

@interface SGDiagnostics ()
@property (nonatomic, strong) NSDate *injectedAt;
@property (nonatomic, assign) BOOL started;

@property (nonatomic, assign) BOOL rctViewClassFound;
@property (nonatomic, assign) BOOL didMoveHooked;
@property (nonatomic, assign) BOOL layoutHooked;
@property (nonatomic, assign) BOOL entryButtonInjected;
@property (nonatomic, assign) NSInteger headerScanCount;
@property (nonatomic, copy) NSString *lastHeaderSummary;
@property (nonatomic, copy) NSString *lastInjectDetail;

@property (nonatomic, assign) OSStatus lastKeychainReadStatus;
@property (nonatomic, copy) NSString *lastKeychainReadError;
@property (nonatomic, assign) OSStatus lastKeychainWriteStatus;
@property (nonatomic, copy) NSString *lastKeychainWriteError;

@property (nonatomic, copy) NSString *lastAuthStorageDir;
@property (nonatomic, assign) BOOL lastAuthFound;
@property (nonatomic, copy) NSString *lastAuthSteamIDMasked;
@property (nonatomic, copy) NSString *lastAuthAccountName;
@end

static void SGDiagDarwinCallback(CFNotificationCenterRef center,
                                 void *observer,
                                 CFNotificationName name,
                                 const void *object,
                                 CFDictionaryRef userInfo) {
    NSString *noteName = (__bridge NSString *)name;
    if ([noteName isEqualToString:SGDiagNotificationDump]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSError *err = nil;
            NSString *path = [[SGDiagnostics sharedDiagnostics] dumpSnapshotToTempFileWithError:&err];
            if (path) {
                SGLogInfo(@"Diagnostic snapshot dumped to %@", path);
            } else {
                SGLogError(@"Diagnostic snapshot dump failed: %@", err.localizedDescription ?: @"unknown");
            }
        });
    } else if ([noteName isEqualToString:SGDiagNotificationOpenUI]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            SGLogInfo(@"Received remote open-UI notification");
            dispatch_block_t handler = [SGDiagnostics sharedDiagnostics].onRequestOpenUI;
            if (handler) {
                handler();
            } else {
                SGLogError(@"open-UI handler not registered");
            }
        });
    }
}

@implementation SGDiagnostics

+ (instancetype)sharedDiagnostics {
    static SGDiagnostics *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SGDiagnostics alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _injectedAt = [NSDate date];
        _lastHeaderSummary = @"none";
        _lastInjectDetail = @"not_injected";
        _lastKeychainReadStatus = errSecSuccess;
        _lastKeychainReadError = @"";
        _lastKeychainWriteStatus = errSecSuccess;
        _lastKeychainWriteError = @"";
        _lastAuthStorageDir = @"";
        _lastAuthSteamIDMasked = @"";
        _lastAuthAccountName = @"";
    }
    return self;
}

- (void)start {
    @synchronized (self) {
        if (self.started) return;
        self.started = YES;
    }

    CFNotificationCenterRef darwinCenter = CFNotificationCenterGetDarwinNotifyCenter();
    CFNotificationCenterAddObserver(darwinCenter,
                                    (__bridge const void *)self,
                                    SGDiagDarwinCallback,
                                    (__bridge CFStringRef)SGDiagNotificationDump,
                                    NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
    CFNotificationCenterAddObserver(darwinCenter,
                                    (__bridge const void *)self,
                                    SGDiagDarwinCallback,
                                    (__bridge CFStringRef)SGDiagNotificationOpenUI,
                                    NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);

    SGLogInfo(@"Initialized v%@ in %@ (pid=%d); Darwin controls registered: %@, %@",
              kSGHelperVersion,
              [[NSBundle mainBundle] bundleIdentifier] ?: @"unknown",
              getpid(),
              SGDiagNotificationDump,
              SGDiagNotificationOpenUI);
}

#pragma mark - State Recording

- (void)recordHookClassFound:(BOOL)classFound
               didMoveHooked:(BOOL)didMoveHooked
                layoutHooked:(BOOL)layoutHooked {
    @synchronized (self) {
        self.rctViewClassFound = classFound;
        self.didMoveHooked = didMoveHooked;
        self.layoutHooked = layoutHooked;
    }
}

- (void)recordHeaderScanWithSummary:(NSString *)summary {
    @synchronized (self) {
        self.headerScanCount += 1;
        self.lastHeaderSummary = summary ?: @"";
    }
}

- (void)recordEntryButtonInjected:(BOOL)injected detail:(NSString *)detail {
    @synchronized (self) {
        self.entryButtonInjected = injected;
        self.lastInjectDetail = detail ?: @"";
    }
}

- (void)recordKeychainReadStatus:(OSStatus)status errorMessage:(nullable NSString *)errorMessage {
    @synchronized (self) {
        self.lastKeychainReadStatus = status;
        self.lastKeychainReadError = errorMessage ?: @"";
    }
}

- (void)recordKeychainWriteStatus:(OSStatus)status errorMessage:(nullable NSString *)errorMessage {
    @synchronized (self) {
        self.lastKeychainWriteStatus = status;
        self.lastKeychainWriteError = errorMessage ?: @"";
    }
}

- (void)recordAuthContextStorageDir:(nullable NSString *)storageDir
                              found:(BOOL)found
                            steamID:(nullable NSString *)steamID
                        accountName:(nullable NSString *)accountName {
    @synchronized (self) {
        self.lastAuthStorageDir = storageDir ?: @"";
        self.lastAuthFound = found;
        self.lastAuthSteamIDMasked = SGMaskSteamID(steamID);
        self.lastAuthAccountName = accountName ?: @"";
    }
}

#pragma mark - Snapshot Dump

- (NSDictionary<NSString *, id> *)buildSnapshotDictionary {
    NSError *kcErr = nil;
    NSArray<SGTokenModel *> *tokens = [[SGKeychainStore sharedStore] loadAllTokensWithError:&kcErr];

    NSMutableArray<NSDictionary *> *redactedAccounts = [NSMutableArray array];
    for (SGTokenModel *t in tokens) {
        [redactedAccounts addObject:@{
            @"account_name": t.accountName ?: @"",
            @"steamid_masked": SGMaskSteamID(t.steamID),
            @"has_shared_secret": @(t.sharedSecret.length > 0),
            @"has_identity_secret": @(t.identitySecret.length > 0),
            @"has_revocation_code": @(t.revocationCode.length > 0),
            @"status": @(t.status)
        }];
    }

    NSDictionary *uiProbe = @{};
    SGDiagUIProbeBlock probeBlock = self.onRequestUIProbe;
    if (probeBlock) {
        uiProbe = probeBlock() ?: @{};
    }

    @synchronized (self) {
        return @{
            @"version": kSGHelperVersion,
            @"bundle_id": [[NSBundle mainBundle] bundleIdentifier] ?: @"unknown",
            @"pid": @(getpid()),
            @"injected_at": SGISO8601String(self.injectedAt),
            @"dumped_at": SGISO8601String([NSDate date]),
            @"hook": @{
                @"rct_view_class_found": @(self.rctViewClassFound),
                @"did_move_to_window_hooked": @(self.didMoveHooked),
                @"layout_subviews_hooked": @(self.layoutHooked),
                @"entry_button_injected": @(self.entryButtonInjected),
                @"header_scan_count": @(self.headerScanCount),
                @"last_header_summary": self.lastHeaderSummary ?: @"",
                @"last_inject_detail": self.lastInjectDetail ?: @""
            },
            @"keychain": @{
                @"live_load_ok": @(kcErr == nil),
                @"live_load_error": kcErr.localizedDescription ?: @"",
                @"last_read_status": @(self.lastKeychainReadStatus),
                @"last_read_error": self.lastKeychainReadError ?: @"",
                @"last_write_status": @(self.lastKeychainWriteStatus),
                @"last_write_error": self.lastKeychainWriteError ?: @"",
                @"token_count": @(redactedAccounts.count),
                @"accounts": redactedAccounts
            },
            @"auth_context": @{
                @"found": @(self.lastAuthFound),
                @"storage_dir": self.lastAuthStorageDir ?: @"",
                @"steamid_masked": self.lastAuthSteamIDMasked ?: @"",
                @"account_name": self.lastAuthAccountName ?: @""
            },
            @"ui_probe": uiProbe
        };
    }
}

- (nullable NSString *)dumpSnapshotToTempFileWithError:(NSError * _Nullable * _Nullable)error {
    NSDictionary *snapshot = [self buildSnapshotDictionary];
    NSJSONWritingOptions opts = NSJSONWritingPrettyPrinted;
    if (@available(iOS 13.0, macOS 10.15, *)) {
        opts |= NSJSONWritingWithoutEscapingSlashes | NSJSONWritingSortedKeys;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:snapshot options:opts error:error];
    if (!data) {
        return nil;
    }
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:SGDiagSnapshotFilename];
    if (![data writeToFile:path options:NSDataWritingAtomic error:error]) {
        return nil;
    }
    return path;
}

@end
