#import <Foundation/Foundation.h>
#import "Core/SGTOTPGenerator.h"
#import "Core/SGTokenModel.h"
#import "Core/SGTokenParser.h"

static int gFailures = 0;

#define EXPECT_TRUE(cond, msg) do { \
    if (!(cond)) { \
        fprintf(stderr, "[FAIL] %s (line %d)\n", (msg), __LINE__); \
        gFailures++; \
    } else { \
        printf("[PASS] %s\n", (msg)); \
    } \
} while (0)

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        // 1. Base64 & Base32 编解码与严格校验
        const uint8_t rawBytes[20] = {
            0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x30,
            0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x30
        };
        NSData *rawData = [NSData dataWithBytes:rawBytes length:20];
        NSString *b64 = [rawData base64EncodedStringWithOptions:0];
        NSString *b32 = [SGTOTPGenerator encodeBase32:rawData];

        EXPECT_TRUE([[SGTOTPGenerator decodeStrictBase64:b64] isEqualToData:rawData], "Base64 strict decode matches");
        EXPECT_TRUE([SGTOTPGenerator decodeStrictBase64:@"not_valid!base64"] == nil, "Base64 rejects invalid chars");
        EXPECT_TRUE([SGTOTPGenerator decodeStrictBase64:@"abc"] == nil, "Base64 rejects invalid length");
        EXPECT_TRUE([[SGTOTPGenerator decodeStrictBase32:b32] isEqualToData:rawData], "Base32 roundtrip matches");
        EXPECT_TRUE([SGTOTPGenerator decodeStrictBase32:@"INVALID1890"] == nil, "Base32 rejects invalid chars");

        // 2. Steam TOTP 生成（固定时间戳 1700000000）
        NSString *code = [SGTOTPGenerator generateCodeForSharedSecret:b64 atTimestamp:1700000000];
        printf("Generated Steam TOTP at 1700000000: %s\n", code.UTF8String);
        EXPECT_TRUE(code.length == 5, "Steam TOTP length is 5");

        // 3. SDA .maFile 解析与校验
        NSString *maFileJSON = [NSString stringWithFormat:
            @"{\"shared_secret\":\"%@\",\"serial_number\":\"12345\",\"revocation_code\":\"R54321\","
             "\"uri\":\"otpauth://totp/Steam:testuser?secret=%@&issuer=Steam\","
             "\"server_time\":1700000000,\"account_name\":\"testuser\",\"token_gid\":\"abcdef\","
             "\"identity_secret\":\"%@\",\"secret_1\":\"%@\",\"status\":1,"
             "\"Session\":{\"SteamID\":76561198000000001}}",
            b64, b32, b64, b64];

        SGTokenParseResult *maRes = [SGTokenParser parseJSONString:maFileJSON suggestedFilename:nil];
        EXPECT_TRUE(maRes.parseError == nil, "maFile parses without error");
        EXPECT_TRUE(maRes.format == SGImportFormatMaFile, "maFile format detected");
        EXPECT_TRUE(maRes.items.count == 1, "maFile has 1 item");
        EXPECT_TRUE(maRes.items[0].isValid, "maFile passes validation");
        EXPECT_TRUE([maRes.items[0].token.steamID isEqualToString:@"76561198000000001"], "maFile SteamID extracted from Session");
        EXPECT_TRUE(maRes.items[0].uriSecretChecked && maRes.items[0].uriSecretMatched, "maFile URI Base32 matches shared_secret");
        NSDictionary *iosDict = [maRes.items[0].token toIOSAccountDictionary];
        EXPECT_TRUE([iosDict[@"server_time"] isKindOfClass:[NSString class]] && [iosDict[@"server_time"] isEqualToString:@"1700000000"], "server_time converted to string");
        EXPECT_TRUE([iosDict[@"status"] isKindOfClass:[NSNumber class]] && [iosDict[@"status"] integerValue] == 1, "status is integer 1");

        // 4. Android Steamguard-<steamid> 文件（缺 steamid 字段，从文件名提取）
        NSString *androidJSON = [NSString stringWithFormat:
            @"{\"shared_secret\":\"%@\",\"account_name\":\"android_acc\",\"server_time\":1700000100,"
             "\"revocation_code\":\"R99999\",\"identity_secret\":\"%@\"}",
            b64, b64];

        SGTokenParseResult *andRes = [SGTokenParser parseJSONString:androidJSON suggestedFilename:@"Steamguard-76561198000000002"];
        EXPECT_TRUE(andRes.items.count == 1 && andRes.items[0].isValid, "Android file extracts SteamID from filename and validates");
        EXPECT_TRUE([andRes.items[0].token.steamID isEqualToString:@"76561198000000002"], "Android SteamID extracted correctly");

        // 缺文件名也缺 steamid -> 标记 needsSteamID
        SGTokenParseResult *missingSidRes = [SGTokenParser parseJSONString:androidJSON suggestedFilename:nil];
        EXPECT_TRUE(missingSidRes.items.count == 1 && !missingSidRes.items[0].isValid && missingSidRes.items[0].needsSteamID, "Missing SteamID flagged as needsSteamID");

        // 5. URI secret 与 shared_secret 不一致应报错
        NSString *mismatchJSON = [NSString stringWithFormat:
            @"{\"shared_secret\":\"%@\",\"account_name\":\"bad_acc\",\"steamid\":\"76561198000000003\","
             "\"uri\":\"otpauth://totp/Steam:bad_acc?secret=JBSWY3DPEHPK3PXP&issuer=Steam\"}",
            b64];
        SGTokenParseResult *mismatchRes = [SGTokenParser parseJSONString:mismatchJSON suggestedFilename:nil];
        EXPECT_TRUE(mismatchRes.items.count == 1 && !mismatchRes.items[0].isValid && mismatchRes.items[0].uriSecretChecked && !mismatchRes.items[0].uriSecretMatched, "Mismatched URI Base32 secret rejected");

        // 6. iOS 原生整包 JSON 导出与回读
        NSError *err = nil;
        NSString *bundleJSON = [SGTokenParser serializeIOSBundleJSONWithTokens:@[maRes.items[0].token, andRes.items[0].token] error:&err];
        EXPECT_TRUE(bundleJSON.length > 0 && err == nil, "iOS bundle JSON serialized");
        SGTokenParseResult *bundleRes = [SGTokenParser parseJSONString:bundleJSON suggestedFilename:nil];
        EXPECT_TRUE(bundleRes.format == SGImportFormatIOSBundle && bundleRes.items.count == 2, "iOS bundle JSON parsed back with 2 accounts");
        EXPECT_TRUE(bundleRes.items[0].isValid && bundleRes.items[1].isValid, "Both accounts in iOS bundle valid");

        // 7. 撤销码遮罩
        EXPECT_TRUE([[maRes.items[0].token maskedRevocationCode] isEqualToString:@"R•••••"], "Revocation code masked properly");

        printf("\nTotal failures: %d\n", gFailures);
        return gFailures == 0 ? 0 : 1;
    }
}
