#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface SGAuthContextInfo : NSObject
@property (nonatomic, copy, nullable) NSString *steamID;
@property (nonatomic, copy, nullable) NSString *accountName;
@end

/// 严格只读：从 RCTAsyncLocalStorage_V1 读取 AuthContext_1，辅助识别当前登录账号
@interface SGAuthContextReader : NSObject

+ (nullable SGAuthContextInfo *)readCurrentAuthContext;

@end

NS_ASSUME_NONNULL_END
