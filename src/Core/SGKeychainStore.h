#import <Foundation/Foundation.h>
#import "SGTokenModel.h"

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString * const SGKeychainErrorDomain;

@interface SGKeychainStore : NSObject

+ (instancetype)sharedStore;

/// 读取 Keychain 中 SteamGuard_1 的原始 UTF-8 JSON 数据（未找到时返回 nil 且 error 为 nil）
- (nullable NSData *)readRawStateDataWithError:(NSError * _Nullable * _Nullable)error;

/// 写入原始 UTF-8 JSON 数据到 Keychain（SteamGuard_1 / app:no-auth）
- (BOOL)writeRawStateData:(NSData *)data error:(NSError * _Nullable * _Nullable)error;

/// 加载所有已保存的令牌（按账号名/SteamID 排序）
- (nullable NSArray<SGTokenModel *> *)loadAllTokensWithError:(NSError * _Nullable * _Nullable)error;

/// 合并写入（新增或覆盖指定 SteamID 的令牌，保留其他账号不动）
- (BOOL)upsertTokens:(NSArray<SGTokenModel *> *)tokens error:(NSError * _Nullable * _Nullable)error;

/// 删除指定 SteamID 的令牌
- (BOOL)deleteTokenForSteamID:(NSString *)steamID error:(NSError * _Nullable * _Nullable)error;

/// 导出格式化后的 iOS 原生整包 JSON 字符串
- (nullable NSString *)exportPrettyIOSBundleJSONWithError:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
