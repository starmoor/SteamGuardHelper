#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface SGTOTPGenerator : NSObject

/// 严格解码 Base64 字符串（仅允许首尾空白，拒绝非法字符）
+ (nullable NSData *)decodeStrictBase64:(NSString *)base64String;

/// 严格解码 RFC 4648 Base32 字符串（忽略大小写，允许末尾 '=' 填充）
+ (nullable NSData *)decodeStrictBase32:(NSString *)base32String;

/// 编码为标准大写 Base32 字符串（无 padding）
+ (NSString *)encodeBase32:(NSData *)data;

/// 根据 Base64 编码的 shared_secret 和时间戳生成 5 位 Steam Guard 验证码
+ (nullable NSString *)generateCodeForSharedSecret:(NSString *)base64Secret
                                       atTimestamp:(NSTimeInterval)timestamp;

/// 使用当前系统时间生成 5 位 Steam Guard 验证码
+ (nullable NSString *)generateCurrentCodeForSharedSecret:(NSString *)base64Secret;

/// 当前 30 秒周期内剩余秒数 (0, 30]
+ (NSTimeInterval)remainingSecondsAtTimestamp:(NSTimeInterval)timestamp;

/// 从 otpauth:// URI 中提取 secret 查询参数（原样字符串）
+ (nullable NSString *)extractSecretFromOTPAuthURI:(NSString *)uri;

/// 从 otpauth:// URI 中提取账号名（如 Steam:<account_name>）
+ (nullable NSString *)extractAccountNameFromOTPAuthURI:(NSString *)uri;

@end

NS_ASSUME_NONNULL_END
