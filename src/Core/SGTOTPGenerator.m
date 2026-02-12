#import "SGTOTPGenerator.h"
#import <CommonCrypto/CommonHMAC.h>
#import <libkern/OSByteOrder.h>

static const char kSteamGuardAlphabet[] = "23456789BCDFGHJKMNPQRTVWXY";
static const NSUInteger kSteamGuardAlphabetLen = 26;
static const NSUInteger kSteamGuardCodeLength = 5;

@implementation SGTOTPGenerator

+ (nullable NSData *)decodeStrictBase64:(NSString *)base64String {
    if (![base64String isKindOfClass:[NSString class]]) {
        return nil;
    }
    NSString *trimmed = [base64String stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0 || (trimmed.length % 4) != 0) {
        return nil;
    }

    // 校验所有字符都在 Base64 合法字符集内，且 '=' 只出现在末尾最多 2 个
    NSUInteger len = trimmed.length;
    NSUInteger paddingCount = 0;
    for (NSUInteger i = 0; i < len; i++) {
        unichar c = [trimmed characterAtIndex:i];
        BOOL isBase64Char = (c >= 'A' && c <= 'Z') ||
                            (c >= 'a' && c <= 'z') ||
                            (c >= '0' && c <= '9') ||
                            c == '+' || c == '/';
        if (c == '=') {
            paddingCount++;
            if (paddingCount > 2 || i < len - 2) {
                return nil;
            }
        } else if (isBase64Char) {
            if (paddingCount > 0) {
                return nil;
            }
        } else {
            return nil;
        }
    }

    NSData *decoded = [[NSData alloc] initWithBase64EncodedString:trimmed options:0];
    if (decoded.length == 0) {
        return nil;
    }
    return decoded;
}

+ (nullable NSData *)decodeStrictBase32:(NSString *)base32String {
    if (![base32String isKindOfClass:[NSString class]]) {
        return nil;
    }
    NSString *trimmed = [[base32String stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] uppercaseString];
    if (trimmed.length == 0) {
        return nil;
    }

    // 去除末尾合法 padding '='
    while (trimmed.length > 0 && [trimmed characterAtIndex:trimmed.length - 1] == '=') {
        trimmed = [trimmed substringToIndex:trimmed.length - 1];
    }
    if (trimmed.length == 0) {
        return nil;
    }

    NSMutableData *result = [NSMutableData dataWithCapacity:(trimmed.length * 5) / 8];
    uint32_t buffer = 0;
    int bitsLeft = 0;

    for (NSUInteger i = 0; i < trimmed.length; i++) {
        unichar c = [trimmed characterAtIndex:i];
        int val = -1;
        if (c >= 'A' && c <= 'Z') {
            val = c - 'A';
        } else if (c >= '2' && c <= '7') {
            val = c - '2' + 26;
        } else {
            return nil;
        }

        buffer = (buffer << 5) | (uint32_t)val;
        bitsLeft += 5;

        if (bitsLeft >= 8) {
            bitsLeft -= 8;
            uint8_t byte = (uint8_t)((buffer >> bitsLeft) & 0xFF);
            [result appendBytes:&byte length:1];
        }
    }

    if (result.length == 0) {
        return nil;
    }
    return result;
}

+ (NSString *)encodeBase32:(NSData *)data {
    if (data.length == 0) {
        return @"";
    }
    static const char kBase32Alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
    const uint8_t *bytes = (const uint8_t *)data.bytes;
    NSUInteger len = data.length;

    NSMutableString *output = [NSMutableString stringWithCapacity:((len * 8) + 4) / 5];
    uint32_t buffer = 0;
    int bitsLeft = 0;

    for (NSUInteger i = 0; i < len; i++) {
        buffer = (buffer << 8) | bytes[i];
        bitsLeft += 8;
        while (bitsLeft >= 5) {
            bitsLeft -= 5;
            NSUInteger index = (buffer >> bitsLeft) & 0x1F;
            [output appendFormat:@"%c", kBase32Alphabet[index]];
        }
    }

    if (bitsLeft > 0) {
        NSUInteger index = (buffer << (5 - bitsLeft)) & 0x1F;
        [output appendFormat:@"%c", kBase32Alphabet[index]];
    }

    return output;
}

+ (nullable NSString *)generateCodeForSharedSecret:(NSString *)base64Secret
                                       atTimestamp:(NSTimeInterval)timestamp {
    NSData *secretData = [self decodeStrictBase64:base64Secret];
    if (secretData.length == 0) {
        return nil;
    }

    uint64_t timeStep = (uint64_t)floor(timestamp / 30.0);
    uint64_t bigEndianStep = OSSwapHostToBigInt64(timeStep);

    uint8_t hmac[CC_SHA1_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA1, secretData.bytes, secretData.length, &bigEndianStep, sizeof(bigEndianStep), hmac);

    NSUInteger offset = hmac[CC_SHA1_DIGEST_LENGTH - 1] & 0x0F;
    uint32_t codePoint = (((uint32_t)(hmac[offset] & 0x7F)) << 24) |
                         (((uint32_t)(hmac[offset + 1] & 0xFF)) << 16) |
                         (((uint32_t)(hmac[offset + 2] & 0xFF)) << 8) |
                         ((uint32_t)(hmac[offset + 3] & 0xFF));

    char codeChars[kSteamGuardCodeLength + 1];
    for (NSUInteger i = 0; i < kSteamGuardCodeLength; i++) {
        codeChars[i] = kSteamGuardAlphabet[codePoint % kSteamGuardAlphabetLen];
        codePoint /= kSteamGuardAlphabetLen;
    }
    codeChars[kSteamGuardCodeLength] = '\0';

    return [NSString stringWithUTF8String:codeChars];
}

+ (nullable NSString *)generateCurrentCodeForSharedSecret:(NSString *)base64Secret {
    return [self generateCodeForSharedSecret:base64Secret atTimestamp:[[NSDate date] timeIntervalSince1970]];
}

+ (NSTimeInterval)remainingSecondsAtTimestamp:(NSTimeInterval)timestamp {
    double mod = fmod(timestamp, 30.0);
    if (mod < 0) {
        mod += 30.0;
    }
    double rem = 30.0 - mod;
    return rem <= 0 ? 30.0 : rem;
}

+ (nullable NSString *)extractSecretFromOTPAuthURI:(NSString *)uri {
    if (![uri isKindOfClass:[NSString class]] || uri.length == 0) {
        return nil;
    }
    NSURLComponents *components = [NSURLComponents componentsWithString:uri];
    if (!components) {
        return nil;
    }
    for (NSURLQueryItem *item in components.queryItems) {
        if ([item.name.lowercaseString isEqualToString:@"secret"] && item.value.length > 0) {
            return item.value;
        }
    }
    return nil;
}

+ (nullable NSString *)extractAccountNameFromOTPAuthURI:(NSString *)uri {
    if (![uri isKindOfClass:[NSString class]] || uri.length == 0) {
        return nil;
    }
    NSURLComponents *components = [NSURLComponents componentsWithString:uri];
    NSString *path = components.path;
    if (path.length == 0) {
        return nil;
    }
    if ([path hasPrefix:@"/"]) {
        path = [path substringFromIndex:1];
    }
    NSRange colonRange = [path rangeOfString:@":"];
    if (colonRange.location != NSNotFound && colonRange.location + 1 < path.length) {
        return [path substringFromIndex:colonRange.location + 1];
    }
    return path.length > 0 ? path : nil;
}

@end
