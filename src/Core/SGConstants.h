#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// MARK: - Plugin & Host Identity
static NSString * const kSGHelperVersionString       = @"0.1.0";
static NSString * const kSGHelperAuthor              = @"starmoor";
static NSString * const kSGHelperLicense             = @"MIT";
static NSString * const kSGHelperGitHubURL           = @"https://github.com/starmoor/SteamGuardHelper";
static NSString * const kSGSteamBundleID             = @"com.valvesoftware.Steam";

// MARK: - Native iOS Steam Keychain Contract
static NSString * const kSGKeychainService           = @"app:no-auth";
static NSString * const kSGKeychainAccountKey        = @"SteamGuard_1";
static NSString * const kSGKeychainRootAccountsKey   = @"accounts";

// MARK: - React Native AsyncStorage Contract (Read-Only)
static NSString * const kSGAsyncStorageDirName       = @"RCTAsyncLocalStorage_V1";
static NSString * const kSGAsyncStorageManifestName  = @"manifest.json";
static NSString * const kSGAuthContextKey            = @"AuthContext_1";
// md5("AuthContext_1") = 404119f5befb232bffe7739f61e19c00
static NSString * const kSGAuthContextMD5Filename    = @"404119f5befb232bffe7739f61e19c00";

// MARK: - Steam Guard Token JSON Schema Keys
static NSString * const kSGFieldSharedSecret         = @"shared_secret";
static NSString * const kSGFieldSerialNumber         = @"serial_number";
static NSString * const kSGFieldRevocationCode       = @"revocation_code";
static NSString * const kSGFieldURI                  = @"uri";
static NSString * const kSGFieldServerTime           = @"server_time";
static NSString * const kSGFieldAccountName          = @"account_name";
static NSString * const kSGFieldTokenGID             = @"token_gid";
static NSString * const kSGFieldIdentitySecret       = @"identity_secret";
static NSString * const kSGFieldSecret1              = @"secret_1";
static NSString * const kSGFieldStatus               = @"status";
static NSString * const kSGFieldSession              = @"Session";
static NSString * const kSGFieldSessionSteamID       = @"SteamID";
static NSString * const kSGFieldSteamID              = @"steamid";
static NSString * const kSGFieldSteamIDSnake         = @"steam_id";

// MARK: - Hook Target & Header Bar Matching Contract
static NSString * const kSGRCTViewClassName          = @"RCTViewComponentView";
static NSString * const kSGGuardHeaderTitleZH        = @"STEAM 令牌";
static NSString * const kSGGuardHeaderTitleEN        = @"STEAM GUARD";

NS_ASSUME_NONNULL_END
