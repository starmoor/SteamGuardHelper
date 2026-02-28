#import "SGKeychainStore.h"
#import "SGDiagnostics.h"
#import <Security/Security.h>

NSString * const SGKeychainErrorDomain = @"com.steamguard.helper.keychain";

static NSString * const kSGKeychainService = @"app:no-auth";
static NSString * const kSGKeychainAccountKey = @"SteamGuard_1";

@implementation SGKeychainStore

+ (instancetype)sharedStore {
    static SGKeychainStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SGKeychainStore alloc] init];
    });
    return instance;
}

- (NSMutableDictionary *)baseQueryDictionary {
    NSData *accountData = [kSGKeychainAccountKey dataUsingEncoding:NSUTF8StringEncoding];
    NSMutableDictionary *query = [NSMutableDictionary dictionary];
    query[(__bridge id)kSecClass] = (__bridge id)kSecClassGenericPassword;
    query[(__bridge id)kSecAttrService] = kSGKeychainService;
    query[(__bridge id)kSecAttrAccount] = accountData;
    query[(__bridge id)kSecAttrGeneric] = accountData;
    // 注意：注入宿主进程时绝不传 kSecAttrAccessGroup，系统自动使用宿主 App 默认组
    return query;
}

- (nullable NSData *)readRawStateDataWithError:(NSError * _Nullable * _Nullable)error {
    NSMutableDictionary *query = [self baseQueryDictionary];
    query[(__bridge id)kSecReturnData] = @YES;
    query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;

    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status == errSecItemNotFound) {
        [[SGDiagnostics sharedDiagnostics] recordKeychainReadStatus:status errorMessage:nil];
        SGLogInfo(@"Keychain read: SteamGuard_1 not found (errSecItemNotFound)");
        return nil;
    }
    if (status != errSecSuccess) {
        NSString *msg = [NSString stringWithFormat:@"读取 Keychain 失败 (OSStatus: %d)", (int)status];
        [[SGDiagnostics sharedDiagnostics] recordKeychainReadStatus:status errorMessage:msg];
        SGLogError(@"Keychain read failed (OSStatus=%d)", (int)status);
        if (error) {
            *error = [NSError errorWithDomain:SGKeychainErrorDomain
                                         code:status
                                     userInfo:@{ NSLocalizedDescriptionKey: msg }];
        }
        return nil;
    }

    NSData *data = CFBridgingRelease(result);
    if (![data isKindOfClass:[NSData class]]) {
        [[SGDiagnostics sharedDiagnostics] recordKeychainReadStatus:errSecDecode errorMessage:@"Keychain 返回非 NSData"];
        return nil;
    }
    [[SGDiagnostics sharedDiagnostics] recordKeychainReadStatus:errSecSuccess errorMessage:nil];
    return data;
}

- (BOOL)writeRawStateData:(NSData *)data error:(NSError * _Nullable * _Nullable)error {
    if (data.length == 0) {
        if (error) {
            *error = [NSError errorWithDomain:SGKeychainErrorDomain
                                         code:-1
                                     userInfo:@{ NSLocalizedDescriptionKey: @"待写入数据为空" }];
        }
        return NO;
    }

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    id accessibleAttr = (__bridge id)kSecAttrAccessibleAlwaysThisDeviceOnly;
#pragma clang diagnostic pop

    NSMutableDictionary *addQuery = [self baseQueryDictionary];
    addQuery[(__bridge id)kSecAttrAccessible] = accessibleAttr;
    addQuery[(__bridge id)kSecValueData] = data;

    OSStatus status = SecItemAdd((__bridge CFDictionaryRef)addQuery, NULL);
    if (status == errSecDuplicateItem) {
        NSMutableDictionary *updateQuery = [self baseQueryDictionary];
        NSDictionary *attributesToUpdate = @{
            (__bridge id)kSecValueData: data,
            (__bridge id)kSecAttrAccessible: accessibleAttr
        };
        status = SecItemUpdate((__bridge CFDictionaryRef)updateQuery, (__bridge CFDictionaryRef)attributesToUpdate);
    }

    if (status != errSecSuccess) {
        NSString *msg = [NSString stringWithFormat:@"写入 Keychain 失败 (OSStatus: %d)", (int)status];
        [[SGDiagnostics sharedDiagnostics] recordKeychainWriteStatus:status errorMessage:msg];
        SGLogError(@"Keychain write failed (OSStatus=%d)", (int)status);
        if (error) {
            *error = [NSError errorWithDomain:SGKeychainErrorDomain
                                         code:status
                                     userInfo:@{ NSLocalizedDescriptionKey: msg }];
        }
        return NO;
    }
    [[SGDiagnostics sharedDiagnostics] recordKeychainWriteStatus:errSecSuccess errorMessage:nil];
    SGLogInfo(@"Keychain write succeeded (bytes=%lu)", (unsigned long)data.length);
    return YES;
}

- (nullable NSMutableDictionary *)loadMutableStateDictionaryWithError:(NSError * _Nullable * _Nullable)error {
    NSError *readError = nil;
    NSData *rawData = [self readRawStateDataWithError:&readError];
    if (readError) {
        if (error) *error = readError;
        return nil;
    }
    if (rawData.length == 0) {
        return [@{ @"accounts": [NSMutableDictionary dictionary] } mutableCopy];
    }

    NSError *jsonError = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:rawData options:NSJSONReadingMutableContainers error:&jsonError];
    if (jsonError || ![obj isKindOfClass:[NSMutableDictionary class]]) {
        if (error) {
            *error = jsonError ?: [NSError errorWithDomain:SGKeychainErrorDomain
                                                      code:-2
                                                  userInfo:@{ NSLocalizedDescriptionKey: @"Keychain 中 SteamGuard_1 JSON 格式异常" }];
        }
        return nil;
    }

    NSMutableDictionary *root = (NSMutableDictionary *)obj;
    if (![root[@"accounts"] isKindOfClass:[NSMutableDictionary class]]) {
        root[@"accounts"] = [NSMutableDictionary dictionary];
    }
    return root;
}

- (nullable NSArray<SGTokenModel *> *)loadAllTokensWithError:(NSError * _Nullable * _Nullable)error {
    NSMutableDictionary *root = [self loadMutableStateDictionaryWithError:error];
    if (!root) {
        return nil;
    }
    NSDictionary *accounts = root[@"accounts"];
    NSMutableArray<SGTokenModel *> *tokens = [NSMutableArray arrayWithCapacity:accounts.count];
    for (NSString *steamID in accounts) {
        id entry = accounts[steamID];
        if ([entry isKindOfClass:[NSDictionary class]]) {
            SGTokenModel *model = [SGTokenModel modelWithSteamID:steamID dictionary:entry];
            if (model) {
                [tokens addObject:model];
            }
        }
    }

    [tokens sortUsingComparator:^NSComparisonResult(SGTokenModel *a, SGTokenModel *b) {
        NSComparisonResult nameCmp = [a.accountName localizedCaseInsensitiveCompare:b.accountName];
        if (nameCmp != NSOrderedSame) {
            return nameCmp;
        }
        return [a.steamID compare:b.steamID];
    }];
    return tokens;
}

- (BOOL)saveStateDictionary:(NSDictionary *)root error:(NSError * _Nullable * _Nullable)error {
    NSJSONWritingOptions opts = 0;
    if (@available(iOS 13.0, macOS 10.15, *)) {
        opts |= NSJSONWritingWithoutEscapingSlashes;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:root options:opts error:error];
    if (!data) {
        return NO;
    }
    return [self writeRawStateData:data error:error];
}

- (BOOL)upsertTokens:(NSArray<SGTokenModel *> *)tokens error:(NSError * _Nullable * _Nullable)error {
    NSMutableDictionary *root = [self loadMutableStateDictionaryWithError:error];
    if (!root) {
        return NO;
    }
    NSMutableDictionary *accounts = root[@"accounts"];
    for (SGTokenModel *token in tokens) {
        if (token.steamID.length == 0) {
            continue;
        }
        accounts[token.steamID] = [token toIOSAccountDictionary];
    }
    return [self saveStateDictionary:root error:error];
}

- (BOOL)deleteTokenForSteamID:(NSString *)steamID error:(NSError * _Nullable * _Nullable)error {
    if (steamID.length == 0) {
        return NO;
    }
    NSMutableDictionary *root = [self loadMutableStateDictionaryWithError:error];
    if (!root) {
        return NO;
    }
    NSMutableDictionary *accounts = root[@"accounts"];
    [accounts removeObjectForKey:steamID];
    return [self saveStateDictionary:root error:error];
}

- (nullable NSString *)exportPrettyIOSBundleJSONWithError:(NSError * _Nullable * _Nullable)error {
    NSMutableDictionary *root = [self loadMutableStateDictionaryWithError:error];
    if (!root) {
        return nil;
    }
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
