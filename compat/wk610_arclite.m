/* WK610 compatibility archive, installed as libarclite_macosx.a in the WK610
   toolchain. The clang driver links this archive automatically for ObjC
   targets below 10.7. It provides:
   - the ARC runtime entry points (libarclite's real job), implemented on the
     legacy 10.6 runtime with plain message sends;
   - correct implementations of _Block_signature / _Block_has_signature
     (block ABI introspection) and _protocol_getMethodTypeEncoding;
   - inert stubs for XPC / SecTask / CFXPC, which do not exist on 10.6 at all;
     the remote-inspector XPC transport cannot function there, and these make
     such calls degrade to no-ops instead of failing the link;
   - dyld_get_program_sdk_version reporting the 10.6 SDK this port targets. */
#import <Foundation/Foundation.h>
#include <objc/runtime.h>
#include <Block.h>
#include <string.h>

/* ---- ARC runtime (real) ---- */
id objc_retain(id obj) { return [obj retain]; }
void objc_release(id obj) { [obj release]; }
id objc_autorelease(id obj) { return [obj autorelease]; }
id objc_retainAutoreleasedReturnValue(id obj) { return [obj retain]; }
id objc_retainAutoreleaseReturnValue(id obj) { return [[obj retain] autorelease]; }
id objc_autoreleaseReturnValue(id obj) { return [obj autorelease]; }
void *objc_autoreleasePoolPush(void) { return [[NSAutoreleasePool alloc] init]; }
void objc_autoreleasePoolPop(void *pool) { [(NSAutoreleasePool *)pool drain]; }
id objc_storeStrong(id *location, id obj)
{
    id old = *location;
    *location = [obj retain];
    [old release];
    return obj;
}
id objc_retainBlock(id block) { return (id)Block_copy(block); }

/* ---- Blocks signature introspection (real, from the block ABI) ---- */
struct WKBlockDescriptor {
    unsigned long reserved;
    unsigned long size;
};
struct WKBlockLayout {
    void *isa;
    int flags;
    int reserved;
    void (*invoke)(void *, ...);
    struct WKBlockDescriptor *descriptor;
};
enum { WK_BLOCK_HAS_COPY_DISPOSE = (1 << 25), WK_BLOCK_HAS_SIGNATURE = (1 << 30) };

const char *_Block_signature(void *aBlock)
{
    struct WKBlockLayout *block = (struct WKBlockLayout *)aBlock;
    if (!block || !(block->flags & WK_BLOCK_HAS_SIGNATURE))
        return NULL;
    char *desc = (char *)block->descriptor + sizeof(struct WKBlockDescriptor);
    if (block->flags & WK_BLOCK_HAS_COPY_DISPOSE)
        desc += 2 * sizeof(void *);
    return *(const char **)desc;
}
BOOL _Block_has_signature(void *aBlock) { return _Block_signature(aBlock) != NULL; }

/* ---- ObjC protocol helper (real: 10.6 has protocol_getMethodDescription) ---- */
const char *_protocol_getMethodTypeEncoding(Protocol *protocol, SEL sel, BOOL isRequiredMethod, BOOL isInstanceMethod)
{
    struct objc_method_description desc = protocol_getMethodDescription(protocol, sel, isRequiredMethod, isInstanceMethod);
    return desc.types;
}

/* ---- dyld: report the SDK this port targets ---- */
uint32_t dyld_get_program_sdk_version(void) { return (10u << 16) | (6u << 8); }

/* ---- SecTask (10.8+ Security API): no entitlements facility on 10.6 ---- */
typedef struct { unsigned int val[8]; } wk_audit_token_t;
void *SecTaskCreateFromSelf(const void *allocator) { (void)allocator; return NULL; }
void *SecTaskCreateWithAuditToken(const void *allocator, wk_audit_token_t token) { (void)allocator; (void)token; return NULL; }
void *SecTaskCopyValueForEntitlement(void *task, const char *entitlement, void **error)
{
    (void)task; (void)entitlement;
    if (error) *error = NULL;
    return NULL;
}

/* ---- CFXPC bridging (10.8+): inert ---- */
void *_CFXPCCreateCFObjectFromXPCMessage(void *message) { (void)message; return NULL; }
void *_CFXPCCreateXPCMessageWithCFObject(void *object) { (void)object; return NULL; }

/* ---- XPC (absent on 10.6): inert stubs; type objects are unique addresses ---- */
const void *_xpc_type_bool;
const void *_xpc_type_dictionary;
const void *_xpc_type_error;
const void *_xpc_error_connection_invalid;

void *xpc_retain(void *object) { return object; }
void xpc_release(void *object) { (void)object; }
const void *xpc_get_type(void *object) { (void)object; return NULL; }
void *xpc_dictionary_create(const char *const *keys, void *const *values, size_t count)
{ (void)keys; (void)values; (void)count; return NULL; }
void *xpc_dictionary_get_value(void *dictionary, const char *key)
{ (void)dictionary; (void)key; return NULL; }
void xpc_dictionary_set_value(void *dictionary, const char *key, void *value)
{ (void)dictionary; (void)key; (void)value; }
int xpc_bool_get_value(void *object) { (void)object; return 0; }
void *xpc_connection_create_mach_service(const char *name, void *queue, uint64_t flags)
{ (void)name; (void)queue; (void)flags; return NULL; }
void xpc_connection_set_target_queue(void *connection, void *queue) { (void)connection; (void)queue; }
void xpc_connection_set_event_handler(void *connection, void *handler) { (void)connection; (void)handler; }
void xpc_connection_resume(void *connection) { (void)connection; }
void xpc_connection_cancel(void *connection) { (void)connection; }
void xpc_connection_send_message(void *connection, void *message) { (void)connection; (void)message; }
void *xpc_connection_copy_entitlement_value(void *connection, const char *entitlement)
{ (void)connection; (void)entitlement; return NULL; }
wk_audit_token_t xpc_connection_get_audit_token(void *connection)
{
    wk_audit_token_t token;
    memset(&token, 0, sizeof(token));
    (void)connection;
    return token;
}

/* WK610: OpenType feature dictionary keys that modern CoreText exports;
   10.6 CoreText never produces OpenType feature dictionaries, so these
   only need to exist as distinct key constants. */
#include <CoreFoundation/CoreFoundation.h>
const CFStringRef kCTFontOpenTypeFeatureTag = CFSTR("CTFontOpenTypeFeatureTag");
const CFStringRef kCTFontOpenTypeFeatureValue = CFSTR("CTFontOpenTypeFeatureValue");

/* WK610: NSTextAlternativesAttributeName (10.8+ AppKit). */
#include <Foundation/Foundation.h>
NSString * const NSTextAlternativesAttributeName = @"NSTextAlternatives";

/* WK610 (build 223): constants exported by modern frameworks but absent on
   10.6. String values measured from the macOS 26 frameworks on 2026-11-30
   with a dump program (values are the frameworks' own literals). */
const CFStringRef kCTFontCSSFamilySerif = CFSTR("serif");
const CFStringRef kCTFontCSSFamilySansSerif = CFSTR("sans-serif");
const CFStringRef kCTFontCSSFamilyMonospace = CFSTR("monospace");
const CFStringRef kCTFontCSSFamilyCursive = CFSTR("cursive");
const CFStringRef kCTFontCSSFamilyFantasy = CFSTR("fantasy");
const CFStringRef kCTFontCSSWeightAttribute = CFSTR("CTFontCSSWeightAttribute");
const CFStringRef kCTFontCSSWidthAttribute = CFSTR("CTFontCSSWidthAttribute");
const CFStringRef kCTFontFallbackOptionAttribute = CFSTR("NSCTFontFallbackOptionAttribute");
const CFStringRef kCTFontOpticalSizeAttribute = CFSTR("NSCTFontOpticalSizeAttribute");
const CFStringRef kCTFontPostScriptNameAttribute = CFSTR("NSCTFontPostScriptNameAttribute");
const CFStringRef kCTFontUIFontDesignDefault = CFSTR("NSCTFontUIFontDesignDefault");
const CFStringRef kCTFontUIFontDesignTrait = CFSTR("NSCTFontUIFontDesignTrait");
const CFStringRef kCTFontUserInstalledAttribute = CFSTR("NSCTFontUserInstalledAttribute");
const CFStringRef kCTFrameMaximumNumberOfLinesAttributeName = CFSTR("CTFrameMaximumNumberOfLines");
NSString * const kCAFilterColorBurnBlendMode = @"colorBurnBlendMode";
NSString * const kCAFilterColorDodgeBlendMode = @"colorDodgeBlendMode";
NSString * const kCAFilterColorHueRotate = @"colorHueRotate";
NSString * const kCAFilterColorMatrix = @"colorMatrix";
NSString * const kCAFilterColorMonochrome = @"colorMonochrome";
NSString * const kCAFilterColorSaturate = @"colorSaturate";
NSString * const kCAFilterDarkenBlendMode = @"darkenBlendMode";
NSString * const kCAFilterDifferenceBlendMode = @"differenceBlendMode";
NSString * const kCAFilterExclusionBlendMode = @"exclusionBlendMode";
NSString * const kCAFilterHardLightBlendMode = @"hardLightBlendMode";
NSString * const kCAFilterLightenBlendMode = @"lightenBlendMode";
NSString * const kCAFilterMultiplyBlendMode = @"multiplyBlendMode";
NSString * const kCAFilterOverlayBlendMode = @"overlayBlendMode";
NSString * const kCAFilterPlusD = @"plusD";
NSString * const kCAFilterScreenBlendMode = @"screenBlendMode";
NSString * const kCAFilterSoftLightBlendMode = @"softLightBlendMode";
const CFStringRef kCFStreamPropertySourceApplication = CFSTR("kCFStreamPropertySourceApplication");
const CFStringRef kCFStreamSocketSecurityLevelTLSv1_2 = CFSTR("kCFStreamSocketSecurityLevelTLSv1_2");
const CFStringRef kCFURLRequestAllowAllPOSTCaching = CFSTR("kCFURLRequestAllowAllPOSTCaching");
const CFStringRef kCFURLRequestContentDecoderSkipURLCheck = CFSTR("kCFURLRequestContentDecoderSkipURLCheck");
const CFStringRef kCFWebServicesProviderDefaultDisplayNameKey = CFSTR("NSDefaultDisplayName");
const CFStringRef kCFWebServicesTypeWebSearch = CFSTR("NSWebServicesProviderWebSearch");
const CFStringRef kCGImageSourceShouldCacheImmediately = CFSTR("kCGImageSourceShouldCacheImmediately");
const CFStringRef kCGImageSourceSkipMetadata = CFSTR("kCGImageSourceSkipMetadata");
const CFStringRef _kCFStreamSocketSetNoDelay = CFSTR("_kCFStreamSocketSetNoDelay");
const CFStringRef _kCFURLCachePartitionKey = CFSTR("_kCFURLCachePartitionKey");
const CFStringRef _kCFURLStorageSessionIsPrivate = CFSTR("kCFURLStorageSessionIsPrivate");
NSString * const NSURLAuthenticationMethodOAuth = @"NSURLAuthenticationMethodOAuth";
NSString * const NSTextInsertionUndoableAttributeName = @"NSTextInsertionUndoable";
/* Font weight scale (CGFloat), values measured from AppKit 26 on 2026-11-30;
   CoreText SPI uses the same scale. */
const double NSFontWeightUltraLight = -0.8;
const double NSFontWeightThin = -0.6;
const double NSFontWeightLight = -0.4;
const double NSFontWeightRegular = 0.0;
const double NSFontWeightMedium = 0.23;
const double NSFontWeightSemibold = 0.3;
const double NSFontWeightBold = 0.4;
const double NSFontWeightHeavy = 0.56;
const double NSFontWeightBlack = 0.62;
const double kCTFontWeightUltraLight = -0.8;
const double kCTFontWeightThin = -0.6;
const double kCTFontWeightLight = -0.4;
const double kCTFontWeightRegular = 0.0;
const double kCTFontWeightMedium = 0.23;
const double kCTFontWeightSemibold = 0.3;
const double kCTFontWeightBold = 0.4;
const double kCTFontWeightHeavy = 0.56;
const double kCTFontWeightBlack = 0.62;

/* WK610 (build 223): IOPMAssertionCreateWithDescription (10.7.3+) over the
   10.6 IOPMAssertionCreateWithName; details/timeout arguments are dropped. */
#include <IOKit/pwr_mgt/IOPMLib.h>
IOReturn IOPMAssertionCreateWithDescription(CFStringRef AssertionType, CFStringRef AssertionName, CFStringRef AssertionDetails, CFStringRef HumanReadableReason, CFStringRef LocalizationBundlePath, CFTimeInterval Timeout, CFStringRef TimeoutAction, IOPMAssertionID *AssertionID)
{
    (void)AssertionDetails; (void)HumanReadableReason; (void)LocalizationBundlePath; (void)Timeout; (void)TimeoutAction;
    return IOPMAssertionCreateWithName(AssertionType, kIOPMAssertionLevelOn, AssertionName, AssertionID);
}
