#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString * const SGDiagNotificationDump;
extern NSString * const SGDiagNotificationOpenUI;
extern NSString * const SGDiagSnapshotFilename;

/// 统一 os_log 脱敏日志接口（subsystem: com.steamguard.helper）
void SGLogInfo(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
void SGLogError(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);

/// 对 64 位 SteamID 中段脱敏（保留前 7 位与后 4 位），仅用于日志与诊断快照
NSString *SGMaskSteamID(NSString * _Nullable steamID);

typedef NSDictionary<NSString *, id> * _Nonnull (^SGDiagUIProbeBlock)(void);

@interface SGDiagnostics : NSObject

+ (instancetype)sharedDiagnostics;

/// 启动诊断模块并注册 Darwin 通知观察者（幂等）
- (void)start;

/// 由 Hook 层注入：收到远程打开 UI 通知时回调（在主线程执行）
@property (nonatomic, copy, nullable) dispatch_block_t onRequestOpenUI;

/// 由 Hook 层注入：采集顶栏候选视图探测信息的回调（在主线程执行）
@property (nonatomic, copy, nullable) SGDiagUIProbeBlock onRequestUIProbe;

#pragma mark - Runtime State Recording

- (void)recordHookClassFound:(BOOL)classFound
           didMoveHooked:(BOOL)didMoveHooked
            layoutHooked:(BOOL)layoutHooked;

- (void)recordHeaderScanWithSummary:(NSString *)summary;
- (void)recordEntryButtonInjected:(BOOL)injected detail:(NSString *)detail;

- (void)recordKeychainReadStatus:(OSStatus)status errorMessage:(nullable NSString *)errorMessage;
- (void)recordKeychainWriteStatus:(OSStatus)status errorMessage:(nullable NSString *)errorMessage;

- (void)recordAuthContextStorageDir:(nullable NSString *)storageDir
                              found:(BOOL)found
                            steamID:(nullable NSString *)steamID
                        accountName:(nullable NSString *)accountName;

#pragma mark - Snapshot Dump

/// 生成脱敏诊断快照字典（绝不包含 shared_secret / identity_secret / secret_1 / revocation_code / uri）
- (NSDictionary<NSString *, id> *)buildSnapshotDictionary;

/// 将脱敏诊断快照写入 tmp/sghelper_diag.json，返回写入路径
- (nullable NSString *)dumpSnapshotToTempFileWithError:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
