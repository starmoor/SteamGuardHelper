#import "SGTokenModel.h"
#import "SGConstants.h"
#import "SGTOTPGenerator.h"

static NSString *SGStringValue(id value) {
    if ([value isKindOfClass:[NSString class]]) {
        return value;
    }
    if ([value isKindOfClass:[NSNumber class]]) {
        return [(NSNumber *)value stringValue];
    }
    return @"";
}

@implementation SGTokenModel

- (instancetype)init {
    self = [super init];
    if (self) {
        _steamID = @"";
        _sharedSecret = @"";
        _serialNumber = @"";
        _revocationCode = @"";
        _uri = @"";
        _serverTime = @"0";
        _accountName = @"";
        _tokenGID = @"";
        _identitySecret = @"";
        _secret1 = @"";
        _status = 1;
    }
    return self;
}

- (id)copyWithZone:(NSZone *)zone {
    SGTokenModel *copy = [[SGTokenModel allocWithZone:zone] init];
    copy.steamID = self.steamID;
    copy.sharedSecret = self.sharedSecret;
    copy.serialNumber = self.serialNumber;
    copy.revocationCode = self.revocationCode;
    copy.uri = self.uri;
    copy.serverTime = self.serverTime;
    copy.accountName = self.accountName;
    copy.tokenGID = self.tokenGID;
    copy.identitySecret = self.identitySecret;
    copy.secret1 = self.secret1;
    copy.status = self.status;
    copy.extraFields = self.extraFields;
    return copy;
}

+ (nullable instancetype)modelWithSteamID:(NSString *)steamID dictionary:(NSDictionary *)dict {
    if (![dict isKindOfClass:[NSDictionary class]]) {
        return nil;
    }

    SGTokenModel *model = [[SGTokenModel alloc] init];
    model.steamID = SGStringValue(steamID);
    model.sharedSecret = [SGStringValue(dict[kSGFieldSharedSecret]) stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    model.serialNumber = SGStringValue(dict[kSGFieldSerialNumber]);
    model.revocationCode = SGStringValue(dict[kSGFieldRevocationCode]);
    model.uri = SGStringValue(dict[kSGFieldURI]);

    NSString *serverTimeStr = SGStringValue(dict[kSGFieldServerTime]);
    model.serverTime = serverTimeStr.length > 0 ? serverTimeStr : [NSString stringWithFormat:@"%.0f", [[NSDate date] timeIntervalSince1970]];

    model.accountName = SGStringValue(dict[kSGFieldAccountName]);
    if (model.accountName.length == 0 && model.uri.length > 0) {
        NSString *extractedName = [SGTOTPGenerator extractAccountNameFromOTPAuthURI:model.uri];
        if (extractedName.length > 0) {
            model.accountName = extractedName;
        }
    }

    model.tokenGID = SGStringValue(dict[kSGFieldTokenGID]);
    model.identitySecret = [SGStringValue(dict[kSGFieldIdentitySecret]) stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    model.secret1 = [SGStringValue(dict[kSGFieldSecret1]) stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    id statusVal = dict[kSGFieldStatus];
    if ([statusVal isKindOfClass:[NSNumber class]]) {
        model.status = [(NSNumber *)statusVal integerValue];
    } else if ([statusVal isKindOfClass:[NSString class]] && [(NSString *)statusVal length] > 0) {
        model.status = [(NSString *)statusVal integerValue];
    } else {
        model.status = 1;
    }

    // 保留非标准字段（排除 Session，避免混入 iOS Keychain）
    static NSSet *knownKeys = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        knownKeys = [NSSet setWithArray:@[
            kSGFieldSharedSecret, kSGFieldSerialNumber, kSGFieldRevocationCode, kSGFieldURI,
            kSGFieldServerTime, kSGFieldAccountName, kSGFieldTokenGID, kSGFieldIdentitySecret,
            kSGFieldSecret1, kSGFieldStatus, kSGFieldSession, kSGFieldSteamID, kSGFieldSteamIDSnake
        ]];
    });

    NSMutableDictionary *extras = [NSMutableDictionary dictionary];
    for (NSString *key in dict) {
        if (![knownKeys containsObject:key]) {
            extras[key] = dict[key];
        }
    }
    if (extras.count > 0) {
        model.extraFields = extras;
    }

    return model;
}

- (NSString *)resolvedURI {
    if (self.uri.length > 0) {
        return self.uri;
    }
    NSData *secretData = [SGTOTPGenerator decodeStrictBase64:self.sharedSecret];
    if (secretData.length > 0 && self.accountName.length > 0) {
        NSString *b32 = [SGTOTPGenerator encodeBase32:secretData];
        NSString *encodedAccount = [self.accountName stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]] ?: self.accountName;
        return [NSString stringWithFormat:@"otpauth://totp/Steam:%@?secret=%@&issuer=Steam", encodedAccount, b32];
    }
    return @"";
}

- (NSDictionary<NSString *, id> *)toIOSAccountDictionary {
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    if (self.extraFields.count > 0) {
        [dict addEntriesFromDictionary:self.extraFields];
    }
    dict[kSGFieldSharedSecret] = self.sharedSecret ?: @"";
    dict[kSGFieldSerialNumber] = self.serialNumber ?: @"";
    dict[kSGFieldRevocationCode] = self.revocationCode ?: @"";
    dict[kSGFieldURI] = [self resolvedURI];
    dict[kSGFieldServerTime] = self.serverTime.length > 0 ? self.serverTime : [NSString stringWithFormat:@"%.0f", [[NSDate date] timeIntervalSince1970]];
    dict[kSGFieldAccountName] = self.accountName ?: @"";
    dict[kSGFieldTokenGID] = self.tokenGID ?: @"";
    dict[kSGFieldIdentitySecret] = self.identitySecret ?: @"";
    dict[kSGFieldSecret1] = self.secret1 ?: @"";
    dict[kSGFieldStatus] = @(1);
    return dict;
}

- (NSDictionary<NSString *, id> *)toMaFileDictionary {
    NSMutableDictionary *dict = [[self toIOSAccountDictionary] mutableCopy];
    unsigned long long sidNum = strtoull(self.steamID.UTF8String, NULL, 10);
    if (sidNum > 0) {
        dict[kSGFieldSession] = @{
            kSGFieldSessionSteamID: @(sidNum)
        };
    }
    return dict;
}

- (nullable NSString *)toMaFileJSONStringWithError:(NSError * _Nullable * _Nullable)error {
    NSDictionary *dict = [self toMaFileDictionary];
    NSJSONWritingOptions opts = NSJSONWritingPrettyPrinted;
    if (@available(iOS 13.0, macOS 10.15, *)) {
        opts |= NSJSONWritingWithoutEscapingSlashes | NSJSONWritingSortedKeys;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:dict options:opts error:error];
    if (!data) {
        return nil;
    }
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

- (NSString *)maskedRevocationCode {
    if (self.revocationCode.length == 0) {
        return @"无";
    }
    if (self.revocationCode.length <= 1) {
        return @"•••••";
    }
    NSString *prefix = [self.revocationCode substringToIndex:1];
    NSMutableString *stars = [NSMutableString stringWithString:prefix];
    for (NSUInteger i = 1; i < self.revocationCode.length; i++) {
        [stars appendString:@"•"];
    }
    return stars;
}

@end
