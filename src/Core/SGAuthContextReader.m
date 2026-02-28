#import "SGAuthContextReader.h"
#import "SGDiagnostics.h"
#import "SGTokenParser.h"

static NSString * const kAuthContextKey = @"AuthContext_1";
// md5("AuthContext_1") = 404119f5befb232bffe7739f61e19c00
static NSString * const kAuthContextMD5Filename = @"404119f5befb232bffe7739f61e19c00";

@implementation SGAuthContextInfo
@end

@implementation SGAuthContextReader

+ (nullable NSString *)asyncStorageDirectory {
    NSString *appSupport = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject;
    if (appSupport.length == 0) {
        return nil;
    }

    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<NSString *> *candidates = [NSMutableArray array];

    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
    if (bundleID.length > 0) {
        [candidates addObject:[appSupport stringByAppendingPathComponent:[bundleID stringByAppendingPathComponent:@"RCTAsyncLocalStorage_V1"]]];
    }
    [candidates addObject:[appSupport stringByAppendingPathComponent:@"com.valvesoftware.Steam/RCTAsyncLocalStorage_V1"]];

    for (NSString *path in candidates) {
        BOOL isDir = NO;
        if ([fm fileExistsAtPath:path isDirectory:&isDir] && isDir) {
            return path;
        }
    }
    return nil;
}

+ (void)extractInfoFromObject:(id)obj intoInfo:(SGAuthContextInfo *)info depth:(NSInteger)depth {
    if (depth > 6 || !obj) {
        return;
    }
    if ([obj isKindOfClass:[NSString class]]) {
        NSString *str = (NSString *)obj;
        if (str.length > 2 && ([str hasPrefix:@"{"] || [str hasPrefix:@"["])) {
            NSData *data = [str dataUsingEncoding:NSUTF8StringEncoding];
            id nested = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if (nested) {
                [self extractInfoFromObject:nested intoInfo:info depth:depth + 1];
            }
        }
        return;
    }
    if ([obj isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)obj;
        if (info.steamID.length == 0) {
            for (NSString *key in @[@"steamid", @"steamID", @"SteamID", @"strSteamID", @"steam_id"]) {
                id val = dict[key];
                NSString *candidate = nil;
                if ([val isKindOfClass:[NSString class]]) {
                    candidate = val;
                } else if ([val isKindOfClass:[NSNumber class]]) {
                    candidate = [(NSNumber *)val stringValue];
                }
                if ([SGTokenParser isValidSteamID:candidate]) {
                    info.steamID = candidate;
                    break;
                }
            }
        }
        if (info.accountName.length == 0) {
            for (NSString *key in @[@"account_name", @"accountName", @"strAccountName", @"username"]) {
                id val = dict[key];
                if ([val isKindOfClass:[NSString class]] && [(NSString *)val length] > 0) {
                    info.accountName = val;
                    break;
                }
            }
        }
        if (info.steamID.length > 0 && info.accountName.length > 0) {
            return;
        }
        for (id key in dict) {
            [self extractInfoFromObject:dict[key] intoInfo:info depth:depth + 1];
            if (info.steamID.length > 0 && info.accountName.length > 0) {
                return;
            }
        }
    } else if ([obj isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)obj) {
            [self extractInfoFromObject:item intoInfo:info depth:depth + 1];
            if (info.steamID.length > 0 && info.accountName.length > 0) {
                return;
            }
        }
    }
}

+ (nullable SGAuthContextInfo *)readCurrentAuthContext {
    NSString *storageDir = [self asyncStorageDirectory];
    if (storageDir.length == 0) {
        [[SGDiagnostics sharedDiagnostics] recordAuthContextStorageDir:nil found:NO steamID:nil accountName:nil];
        SGLogInfo(@"AuthContext: RCTAsyncLocalStorage_V1 directory not found");
        return nil;
    }

    NSString *rawAuthJSON = nil;
    NSString *manifestPath = [storageDir stringByAppendingPathComponent:@"manifest.json"];
    NSData *manifestData = [NSData dataWithContentsOfFile:manifestPath];
    if (manifestData.length > 0) {
        id manifestObj = [NSJSONSerialization JSONObjectWithData:manifestData options:0 error:nil];
        if ([manifestObj isKindOfClass:[NSDictionary class]]) {
            id entry = manifestObj[kAuthContextKey];
            if ([entry isKindOfClass:[NSString class]]) {
                rawAuthJSON = (NSString *)entry;
            } else if (entry == [NSNull null]) {
                NSString *externalPath = [storageDir stringByAppendingPathComponent:kAuthContextMD5Filename];
                rawAuthJSON = [NSString stringWithContentsOfFile:externalPath encoding:NSUTF8StringEncoding error:nil];
            }
        }
    }

    if (rawAuthJSON.length == 0) {
        NSString *externalPath = [storageDir stringByAppendingPathComponent:kAuthContextMD5Filename];
        rawAuthJSON = [NSString stringWithContentsOfFile:externalPath encoding:NSUTF8StringEncoding error:nil];
    }

    if (rawAuthJSON.length == 0) {
        [[SGDiagnostics sharedDiagnostics] recordAuthContextStorageDir:storageDir found:NO steamID:nil accountName:nil];
        SGLogInfo(@"AuthContext: no AuthContext_1 payload found");
        return nil;
    }

    SGAuthContextInfo *info = [[SGAuthContextInfo alloc] init];
    [self extractInfoFromObject:rawAuthJSON intoInfo:info depth:0];

    if (info.steamID.length == 0 && info.accountName.length == 0) {
        [[SGDiagnostics sharedDiagnostics] recordAuthContextStorageDir:storageDir found:NO steamID:nil accountName:nil];
        SGLogInfo(@"AuthContext: payload parsed but no steamID/accountName extracted");
        return nil;
    }
    [[SGDiagnostics sharedDiagnostics] recordAuthContextStorageDir:storageDir found:YES steamID:info.steamID accountName:info.accountName];
    SGLogInfo(@"AuthContext matched: account=%@ steamid=%@", info.accountName ?: @"", SGMaskSteamID(info.steamID));
    return info;
}

@end
