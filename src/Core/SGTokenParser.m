#import "SGTokenParser.h"
#import "SGConstants.h"
#import "SGTOTPGenerator.h"

@implementation SGTokenValidationResult
@end

@implementation SGTokenParseResult
@end

@implementation SGTokenParser

+ (BOOL)isValidSteamID:(nullable NSString *)steamID {
    if (![steamID isKindOfClass:[NSString class]]) {
        return NO;
    }
    NSString *trimmed = [steamID stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length < 15 || trimmed.length > 20) {
        return NO;
    }
    NSCharacterSet *nonDigits = [[NSCharacterSet decimalDigitCharacterSet] invertedSet];
    if ([trimmed rangeOfCharacterFromSet:nonDigits].location != NSNotFound) {
        return NO;
    }
    unsigned long long val = strtoull(trimmed.UTF8String, NULL, 10);
    // Steam64 Individual ID 通常 >= 76561197960265728 (0x0110000100000000)
    return val >= 76561197960265728ULL;
}

+ (nullable NSString *)extractSteamIDFromFilename:(nullable NSString *)filename {
    if (![filename isKindOfClass:[NSString class]] || filename.length == 0) {
        return nil;
    }
    NSString *base = [filename lastPathComponent];
    NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:@"(7656119\\d{10})"
                                                                           options:0
                                                                             error:nil];
    NSTextCheckingResult *match = [regex firstMatchInString:base options:0 range:NSMakeRange(0, base.length)];
    if (match && match.numberOfRanges > 1) {
        return [base substringWithRange:[match rangeAtIndex:1]];
    }
    return nil;
}

+ (nullable NSString *)extractSteamIDFromDictionary:(NSDictionary *)dict {
    // 1. 顶层 steamid / steam_id / SteamID
    for (NSString *key in @[kSGFieldSteamID, kSGFieldSteamIDSnake, kSGFieldSessionSteamID, @"steamId"]) {
        id val = dict[key];
        if ([val isKindOfClass:[NSString class]] && [(NSString *)val length] > 0) {
            return [(NSString *)val stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        }
        if ([val isKindOfClass:[NSNumber class]] && [(NSNumber *)val unsignedLongLongValue] > 0) {
            return [(NSNumber *)val stringValue];
        }
    }
    // 2. Session.SteamID (SDA .maFile)
    id session = dict[kSGFieldSession];
    if ([session isKindOfClass:[NSDictionary class]]) {
        for (NSString *key in @[kSGFieldSessionSteamID, kSGFieldSteamID, kSGFieldSteamIDSnake]) {
            id val = session[key];
            if ([val isKindOfClass:[NSString class]] && [(NSString *)val length] > 0) {
                return [(NSString *)val stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            }
            if ([val isKindOfClass:[NSNumber class]] && [(NSNumber *)val unsignedLongLongValue] > 0) {
                return [(NSNumber *)val stringValue];
            }
        }
    }
    return nil;
}

+ (SGTokenValidationResult *)validateToken:(SGTokenModel *)token {
    SGTokenValidationResult *res = [[SGTokenValidationResult alloc] init];
    res.token = token;

    NSMutableArray<NSString *> *errors = [NSMutableArray array];
    NSMutableArray<NSString *> *warnings = [NSMutableArray array];

    // 1. 校验 SteamID
    NSString *sid = [token.steamID stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    token.steamID = sid ?: @"";
    if (token.steamID.length == 0) {
        res.needsSteamID = YES;
        [errors addObject:@"缺少 64 位 SteamID，请手动补填"];
    } else if (![self isValidSteamID:token.steamID]) {
        res.needsSteamID = YES;
        [errors addObject:@"SteamID 格式无效（应为 7656119 开头的 17 位数字）"];
    }

    // 2. 校验 account_name
    NSString *acc = [token.accountName stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    token.accountName = acc ?: @"";
    if (token.accountName.length == 0) {
        res.needsAccountName = YES;
        [errors addObject:@"缺少账号名 (account_name)"];
    }

    // 3. 校验 shared_secret Base64 合法性
    NSData *sharedSecretData = [SGTOTPGenerator decodeStrictBase64:token.sharedSecret];
    if (!sharedSecretData) {
        res.sharedSecretValid = NO;
        [errors addObject:@"shared_secret 不是合法的 Base64 密钥"];
    } else {
        res.sharedSecretValid = YES;
        if (sharedSecretData.length != 20) {
            [warnings addObject:[NSString stringWithFormat:@"shared_secret 长度为 %lu 字节（标准为 20 字节）", (unsigned long)sharedSecretData.length]];
        }
    }

    // 4. 校验 uri 内 Base32 密钥与 shared_secret 一致性
    if (token.uri.length > 0) {
        NSString *uriSecretB32 = [SGTOTPGenerator extractSecretFromOTPAuthURI:token.uri];
        if (uriSecretB32.length > 0) {
            res.uriSecretChecked = YES;
            NSData *uriSecretData = [SGTOTPGenerator decodeStrictBase32:uriSecretB32];
            if (!uriSecretData) {
                res.uriSecretMatched = NO;
                [errors addObject:@"uri 中的 Base32 secret 格式非法"];
            } else if (sharedSecretData && ![uriSecretData isEqualToData:sharedSecretData]) {
                res.uriSecretMatched = NO;
                [errors addObject:@"shared_secret 与 uri 中的 Base32 密钥不一致"];
            } else if (sharedSecretData) {
                res.uriSecretMatched = YES;
            }
        } else {
            [warnings addObject:@"uri 中未包含 secret 参数，将仅使用 shared_secret"];
        }
    }

    // 5. 校验可选密钥字段 Base64 合法性
    if (token.identitySecret.length > 0 && ![SGTOTPGenerator decodeStrictBase64:token.identitySecret]) {
        [errors addObject:@"identity_secret 不是合法的 Base64 字符串"];
    }
    if (token.secret1.length > 0 && ![SGTOTPGenerator decodeStrictBase64:token.secret1]) {
        [errors addObject:@"secret_1 不是合法的 Base64 字符串"];
    }

    if (token.identitySecret.length == 0) {
        [warnings addObject:@"缺少 identity_secret，交易/市场确认可能不可用"];
    }

    res.errors = errors;
    res.warnings = warnings;
    res.isValid = (errors.count == 0);
    return res;
}

+ (SGTokenParseResult *)parseJSONString:(NSString *)jsonString
                       suggestedFilename:(nullable NSString *)filename {
    SGTokenParseResult *result = [[SGTokenParseResult alloc] init];
    result.format = SGImportFormatUnknown;
    result.items = @[];

    if (![jsonString isKindOfClass:[NSString class]]) {
        result.parseError = @"输入内容为空";
        return result;
    }

    NSString *trimmed = [jsonString stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        result.parseError = @"输入内容为空";
        return result;
    }

    NSData *data = [trimmed dataUsingEncoding:NSUTF8StringEncoding];
    NSError *jsonError = nil;
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
    if (jsonError || ![root isKindOfClass:[NSDictionary class]]) {
        result.parseError = [NSString stringWithFormat:@"JSON 解析失败：%@", jsonError.localizedDescription ?: @"根对象必须是 JSON 字典"];
        return result;
    }

    NSDictionary *rootDict = (NSDictionary *)root;

    // 情况 1：iOS 原生整包 JSON {"accounts": {"<steamid>": {...}}}
    id accountsObj = rootDict[kSGKeychainRootAccountsKey];
    if ([accountsObj isKindOfClass:[NSDictionary class]]) {
        result.format = SGImportFormatIOSBundle;
        NSDictionary *accountsDict = (NSDictionary *)accountsObj;
        if (accountsDict.count == 0) {
            result.parseError = @"accounts 字典为空，未找到任何令牌";
            return result;
        }

        NSMutableArray<SGTokenValidationResult *> *items = [NSMutableArray array];
        NSArray<NSString *> *sortedKeys = [[accountsDict allKeys] sortedArrayUsingSelector:@selector(compare:)];
        for (NSString *key in sortedKeys) {
            id accDict = accountsDict[key];
            if (![accDict isKindOfClass:[NSDictionary class]]) {
                continue;
            }
            SGTokenModel *model = [SGTokenModel modelWithSteamID:key dictionary:accDict];
            if (model) {
                [items addObject:[self validateToken:model]];
            }
        }
        if (items.count == 0) {
            result.parseError = @"accounts 中未找到有效的令牌对象";
            return result;
        }
        result.items = items;
        return result;
    }

    // 情况 2 & 3：单账号 JSON（SDA .maFile 或 Android 导出 JSON / Steamguard-<steamid>）
    BOOL hasSession = [rootDict[kSGFieldSession] isKindOfClass:[NSDictionary class]];
    result.format = hasSession ? SGImportFormatMaFile : SGImportFormatAndroidGuard;

    NSString *steamID = [self extractSteamIDFromDictionary:rootDict];
    if (steamID.length == 0) {
        steamID = [self extractSteamIDFromFilename:filename] ?: @"";
    }

    SGTokenModel *model = [SGTokenModel modelWithSteamID:steamID dictionary:rootDict];
    if (!model) {
        result.parseError = @"无法解析令牌字段";
        return result;
    }

    result.items = @[[self validateToken:model]];
    return result;
}

+ (nullable NSString *)serializeIOSBundleJSONWithTokens:(NSArray<SGTokenModel *> *)tokens
                                                  error:(NSError * _Nullable * _Nullable)error {
    NSMutableDictionary *accounts = [NSMutableDictionary dictionary];
    for (SGTokenModel *token in tokens) {
        if (token.steamID.length > 0) {
            accounts[token.steamID] = [token toIOSAccountDictionary];
        }
    }
    NSDictionary *root = @{ kSGKeychainRootAccountsKey: accounts };
    NSJSONWritingOptions opts = NSJSONWritingPrettyPrinted;
    if (@available(iOS 13.0, macOS 10.15, *)) {
        opts |= NSJSONWritingWithoutEscapingSlashes | NSJSONWritingSortedKeys;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:root options:opts error:error];
    if (!data) {
        return nil;
    }
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

@end
