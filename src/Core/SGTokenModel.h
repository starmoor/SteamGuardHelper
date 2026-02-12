#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface SGTokenModel : NSObject <NSCopying>

@property (nonatomic, copy) NSString *steamID;
@property (nonatomic, copy) NSString *sharedSecret;
@property (nonatomic, copy) NSString *serialNumber;
@property (nonatomic, copy) NSString *revocationCode;
@property (nonatomic, copy) NSString *uri;
@property (nonatomic, copy) NSString *serverTime;
@property (nonatomic, copy) NSString *accountName;
@property (nonatomic, copy) NSString *tokenGID;
@property (nonatomic, copy) NSString *identitySecret;
@property (nonatomic, copy) NSString *secret1;
@property (nonatomic, assign) NSInteger status;

/// 保留导入/读取时的额外未知字段，避免覆盖丢失
@property (nonatomic, copy, nullable) NSDictionary<NSString *, id> *extraFields;

/// 从 iOS Keychain `accounts[steamID]` 字典构造
+ (nullable instancetype)modelWithSteamID:(NSString *)steamID dictionary:(NSDictionary *)dict;

/// 转为 iOS Keychain `accounts[steamID]` 标准字典
- (NSDictionary<NSString *, id> *)toIOSAccountDictionary;

/// 转为兼容 SDA / ASF / Android 的 `.maFile` 字典
- (NSDictionary<NSString *, id> *)toMaFileDictionary;

/// 导出单账号 `.maFile` 格式化 JSON 字符串
- (nullable NSString *)toMaFileJSONStringWithError:(NSError * _Nullable * _Nullable)error;

/// 生成遮罩后的撤销码（例如 R•••••）
- (NSString *)maskedRevocationCode;

@end

NS_ASSUME_NONNULL_END
