#import <Foundation/Foundation.h>
#import "SGTokenModel.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SGImportFormat) {
    SGImportFormatUnknown = 0,
    SGImportFormatIOSBundle,    // {"accounts": {"<steamid>": {...}}}
    SGImportFormatMaFile,       // SDA .maFile (Session.SteamID / top-level steamid)
    SGImportFormatAndroidGuard, // Android 导出 JSON / Steamguard-<steamid>
};

@interface SGTokenValidationResult : NSObject

@property (nonatomic, strong) SGTokenModel *token;
@property (nonatomic, assign) BOOL isValid;
@property (nonatomic, assign) BOOL needsSteamID;
@property (nonatomic, assign) BOOL needsAccountName;
@property (nonatomic, assign) BOOL sharedSecretValid;
@property (nonatomic, assign) BOOL uriSecretChecked;
@property (nonatomic, assign) BOOL uriSecretMatched;
@property (nonatomic, copy) NSArray<NSString *> *errors;
@property (nonatomic, copy) NSArray<NSString *> *warnings;

@end

@interface SGTokenParseResult : NSObject

@property (nonatomic, assign) SGImportFormat format;
@property (nonatomic, copy) NSArray<SGTokenValidationResult *> *items;
@property (nonatomic, copy, nullable) NSString *parseError;

@end

@interface SGTokenParser : NSObject

/// 解析导入的原始文本（可选传入文件名以辅助提取 SteamID）
+ (SGTokenParseResult *)parseJSONString:(NSString *)jsonString
                       suggestedFilename:(nullable NSString *)filename;

/// 校验单个 SGTokenModel（在用户补填 SteamID 或账号名后也可再次调用）
+ (SGTokenValidationResult *)validateToken:(SGTokenModel *)token;

/// 从文件名提取 64 位 SteamID（如 Steamguard-7656119... 或 7656119....maFile）
+ (nullable NSString *)extractSteamIDFromFilename:(nullable NSString *)filename;

/// 判断是否为合法 64 位 SteamID 字符串
+ (BOOL)isValidSteamID:(nullable NSString *)steamID;

/// 导出 iOS 原生整包 JSON 字符串
+ (nullable NSString *)serializeIOSBundleJSONWithTokens:(NSArray<SGTokenModel *> *)tokens
                                                  error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
