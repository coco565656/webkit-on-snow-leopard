/* WK610 compat round 2 (build 224): C SPI functions absent on 10.6.
   Groups:
   - CommonCrypto asymmetric cryptors: unimplemented (return kCCUnimplemented
     -4305); WebCrypto RSA/EC operations fail gracefully at runtime.
   - CFNetwork storage-session / priority SPI: safe no-ops / NULL.
   - DataDetectors + Speech SPI: NULL returns (features off).
   - AppKit elastic-scroll SPI: identity approximations (legacy scrollers).
   - CoreGraphics SPI: implemented over 10.6 CG where feasible.
   - CoreText SPI: implemented over 10.6 CT where feasible. */
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <CoreText/CoreText.h>
#include <IOSurface/IOSurface.h>
#include <string.h>
#include <stdlib.h>

/* ---------- CommonCrypto asymmetric SPI (unimplemented) ---------- */
typedef int32_t CCCryptorStatus;
typedef int32_t CCStatus;
typedef struct _CCECCryptor *CCECCryptorRef;
typedef struct _CCRSACryptor *CCRSACryptorRef;
#define WK610_CC_UNIMPL (-4305)

CCCryptorStatus CCECCryptorGeneratePair(size_t keysize, CCECCryptorRef *publicKey, CCECCryptorRef *privateKey)
{ (void)keysize; if (publicKey) *publicKey = NULL; if (privateKey) *privateKey = NULL; return WK610_CC_UNIMPL; }
void CCECCryptorRelease(CCECCryptorRef key) { (void)key; }
CCCryptorStatus CCECCryptorImportKey(int format, const void *keyPackage, size_t keyPackageLen, int keyType, CCECCryptorRef *key)
{ (void)format; (void)keyPackage; (void)keyPackageLen; (void)keyType; if (key) *key = NULL; return WK610_CC_UNIMPL; }
CCCryptorStatus CCECCryptorExportKey(int format, void *keyPackage, size_t *keyPackageLen, int keyType, CCECCryptorRef key)
{ (void)format; (void)keyPackage; (void)keyPackageLen; (void)keyType; (void)key; return WK610_CC_UNIMPL; }
int CCECGetKeySize(CCECCryptorRef key) { (void)key; return 0; }
CCCryptorStatus CCECCryptorCreateFromData(size_t keySize, uint8_t *qX, size_t qXLength, uint8_t *qY, size_t qYLength, CCECCryptorRef *ref)
{ (void)keySize; (void)qX; (void)qXLength; (void)qY; (void)qYLength; if (ref) *ref = NULL; return WK610_CC_UNIMPL; }
CCCryptorStatus CCECCryptorComputeSharedSecret(CCECCryptorRef privateKey, CCECCryptorRef publicKey, void *out, size_t *outLen)
{ (void)privateKey; (void)publicKey; (void)out; (void)outLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCECCryptorSignHash(CCECCryptorRef privateKey, const void *hashToSign, size_t hashSignLen, void *signedData, size_t *signedDataLen)
{ (void)privateKey; (void)hashToSign; (void)hashSignLen; (void)signedData; (void)signedDataLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCECCryptorVerifyHash(CCECCryptorRef publicKey, const void *hash, size_t hashLen, const void *signedData, size_t signedDataLen, uint32_t *valid)
{ (void)publicKey; (void)hash; (void)hashLen; (void)signedData; (void)signedDataLen; if (valid) *valid = 0; return WK610_CC_UNIMPL; }
CCStatus CCKeyDerivationHMac(uint32_t algorithm, uint32_t digest, unsigned rounds, const void *kdk, size_t kdkLen, const void *label, size_t labelLen, const void *context, size_t contextLen, const void *iv, size_t ivLen, const void *salt, size_t saltLen, void *derivedKey, size_t derivedKeyLen)
{ (void)algorithm; (void)digest; (void)rounds; (void)kdk; (void)kdkLen; (void)label; (void)labelLen; (void)context; (void)contextLen; (void)iv; (void)ivLen; (void)salt; (void)saltLen; (void)derivedKey; (void)derivedKeyLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSACryptorCreateFromData(int keyType, const uint8_t *modulus, size_t modulusLength, const uint8_t *exponent, size_t exponentLength, const uint8_t *p, size_t pLength, const uint8_t *q, size_t qLength, CCRSACryptorRef *ref)
{ (void)keyType; (void)modulus; (void)modulusLength; (void)exponent; (void)exponentLength; (void)p; (void)pLength; (void)q; (void)qLength; if (ref) *ref = NULL; return WK610_CC_UNIMPL; }
void CCRSACryptorRelease(CCRSACryptorRef key) { (void)key; }
CCCryptorStatus CCRSACryptorGeneratePair(size_t keySize, CCRSACryptorRef *publicKey, CCRSACryptorRef *privateKey)
{ (void)keySize; if (publicKey) *publicKey = NULL; if (privateKey) *privateKey = NULL; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSACryptorImport(int keyType, const void *keyData, size_t keyDataLen, CCRSACryptorRef *key)
{ (void)keyType; (void)keyData; (void)keyDataLen; if (key) *key = NULL; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSACryptorExport(CCRSACryptorRef key, int keyType, void *keyData, size_t *keyDataLen)
{ (void)key; (void)keyType; (void)keyData; (void)keyDataLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSACryptorGetPublicKeyFromPrivateKey(CCRSACryptorRef privateKey, CCRSACryptorRef *publicKey)
{ (void)privateKey; if (publicKey) *publicKey = NULL; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSACryptorEncrypt(CCRSACryptorRef key, int padding, const void *dataIn, size_t dataInLen, void *dataOut, size_t *dataOutLen)
{ (void)key; (void)padding; (void)dataIn; (void)dataInLen; (void)dataOut; (void)dataOutLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSACryptorDecrypt(CCRSACryptorRef key, int padding, const void *dataIn, size_t dataInLen, void *dataOut, size_t *dataOutLen)
{ (void)key; (void)padding; (void)dataIn; (void)dataInLen; (void)dataOut; (void)dataOutLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSACryptorSign(CCRSACryptorRef key, int padding, const void *hash, size_t hashLen, int digest, void *signedData, size_t *signedDataLen)
{ (void)key; (void)padding; (void)hash; (void)hashLen; (void)digest; (void)signedData; (void)signedDataLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSACryptorVerify(CCRSACryptorRef key, int padding, const void *hash, size_t hashLen, int digest, const void *signedData, size_t signedDataLen)
{ (void)key; (void)padding; (void)hash; (void)hashLen; (void)digest; (void)signedData; (void)signedDataLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSAGetKeyComponents(CCRSACryptorRef key, uint8_t *modulus, size_t *modulusLen, uint8_t *exponent, size_t *exponentLen, uint8_t *p, size_t *pLen, uint8_t *q, size_t *qLen)
{ (void)key; (void)modulus; (void)modulusLen; (void)exponent; (void)exponentLen; (void)p; (void)pLen; (void)q; (void)qLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSAGetCRTComponentsSizes(CCRSACryptorRef key, size_t *dpLen, size_t *dqLen, size_t *qinvLen)
{ (void)key; (void)dpLen; (void)dqLen; (void)qinvLen; return WK610_CC_UNIMPL; }
CCCryptorStatus CCRSAGetCRTComponents(CCRSACryptorRef key, uint8_t *dp, size_t dpLen, uint8_t *dq, size_t dqLen, uint8_t *qinv, size_t qinvLen)
{ (void)key; (void)dp; (void)dpLen; (void)dq; (void)dqLen; (void)qinv; (void)qinvLen; return WK610_CC_UNIMPL; }
int CCRSAGetKeyType(CCRSACryptorRef key) { (void)key; return 0; }

/* ---------- CFNetwork SPI (no storage sessions on 10.6) ---------- */
typedef const struct __CFURLRequest *CFURLRequestRef;
typedef struct __CFURLRequest *CFMutableURLRequestRef;
CFIndex CFURLRequestGetRequestPriority(CFURLRequestRef request) { (void)request; return 0; }
void CFURLRequestSetRequestPriority(CFMutableURLRequestRef request, CFIndex priority) { (void)request; (void)priority; }
void CFURLRequestSetShouldPipelineHTTP(CFMutableURLRequestRef request, Boolean shouldPipeline) { (void)request; (void)shouldPipeline; }
void _CFURLRequestSetStorageSession(CFMutableURLRequestRef request, const void *session) { (void)request; (void)session; }
const void *_CFURLStorageSessionCreate(const void *allocator, const void *identifier, const void *properties) { (void)allocator; (void)identifier; (void)properties; return NULL; }
const void *_CFURLStorageSessionCopyCache(const void *session) { (void)session; return NULL; }
const void *_CFURLStorageSessionCopyCookieStorage(const void *session) { (void)session; return NULL; }
const void *_CFCachedURLResponseGetMemMappedData(const void *response) { (void)response; return NULL; }
void _CFCachedURLResponseSetBecameFileBackedCallBackBlock(const void *response, const void *block) { (void)response; (void)block; }
void _CFHTTPMessageSetResponseProxyURL(const void *message, const void *proxyURL) { (void)message; (void)proxyURL; }
Boolean _CFHostIsDomainTopLevel(const void *host) { (void)host; return false; }
Boolean _CFNetworkIsKnownHSTSHostWithSession(const void *host, const void *session) { (void)host; (void)session; return false; }
const void *_CFWebServicesCopyProviderInfo(const void *type) { (void)type; return NULL; }

/* ---------- DataDetectors / Speech SPI (features off) ---------- */
const void *DDScannerCreate(const void *allocator, const void *options, const void *types) { (void)allocator; (void)options; (void)types; return NULL; }
const void *DDScanQueryCreateFromString(const void *allocator, const void *string, CFRange range) { (void)allocator; (void)string; (void)range; return NULL; }
Boolean DDScannerScanQuery(const void *scanner, const void *query) { (void)scanner; (void)query; return false; }
const void *DDScannerCopyResultsWithOptions(const void *scanner, const void *options) { (void)scanner; (void)options; return NULL; }
CFTypeID DDResultGetCFTypeID(void) { return 0; }
CFRange DDResultGetRange(const void *result) { (void)result; return CFRangeMake(0, 0); }
const void *CopySpeechSynthesisVoicesForMode(const void *mode) { (void)mode; return NULL; }
const void *GetIdentifierStringForPreferredVoiceInListWithLocale(const void *voices, const void *locale) { (void)voices; (void)locale; return NULL; }

/* ---------- AppKit SPI ---------- */
void NSInitializeCGFocusRingStyleForTime(double time) { (void)time; }
double _NSElasticDeltaForReboundDelta(double reboundDelta, double factor) { (void)factor; return reboundDelta; }
double _NSElasticDeltaForTimeDelta(double timeDelta, double factor) { (void)timeDelta; (void)factor; return 0; }
double _NSReboundDeltaForElasticDelta(double elasticDelta, double factor) { (void)factor; return elasticDelta; }

/* ---------- CoreGraphics SPI over 10.6 CG ---------- */
void CGContextDrawPathDirect(CGContextRef context, CGPathDrawingMode mode, CGPathRef path, const CGRect *boundingBox)
{
    (void)boundingBox;
    CGContextSaveGState(context);
    CGContextAddPath(context, path);
    CGContextDrawPath(context, mode);
    CGContextRestoreGState(context);
}
bool CGContextDrawsWithCorrectShadowOffsets(CGContextRef context) { (void)context; return false; }
bool CGFontRenderingGetFontSmoothingDisabled(void) { return false; }
CGColorSpaceRef CGContextCopyDeviceColorSpace(CGContextRef context)
{
    CGColorSpaceRef space = CGBitmapContextGetColorSpace(context);
    if (!space)
        space = CGColorSpaceCreateDeviceRGB();
    else
        CFRetain(space);
    return space;
}
void CGPathAddUnevenCornersRoundedRect(CGMutablePathRef path, const CGAffineTransform *transform, CGRect rect, CGFloat topLeft, CGFloat topRight, CGFloat bottomRight, CGFloat bottomLeft)
{
    CGAffineTransform t = transform ? *transform : CGAffineTransformIdentity;
    CGFloat minX = CGRectGetMinX(rect), minY = CGRectGetMinY(rect);
    CGFloat maxX = CGRectGetMaxX(rect), maxY = CGRectGetMaxY(rect);
    CGPathMoveToPoint(path, &t, minX + topLeft, minY);
    CGPathAddLineToPoint(path, &t, maxX - topRight, minY);
    CGPathAddArcToPoint(path, &t, maxX, minY, maxX, minY + topRight, topRight);
    CGPathAddLineToPoint(path, &t, maxX, maxY - bottomRight);
    CGPathAddArcToPoint(path, &t, maxX, maxY, maxX - bottomRight, maxY, bottomRight);
    CGPathAddLineToPoint(path, &t, minX + bottomLeft, maxY);
    CGPathAddArcToPoint(path, &t, minX, maxY, minX, maxY - bottomLeft, bottomLeft);
    CGPathAddLineToPoint(path, &t, minX, minY + topLeft);
    CGPathAddArcToPoint(path, &t, minX, minY, minX + topLeft, minY, topLeft);
    CGPathCloseSubpath(path);
}
CGContextRef CGIOSurfaceContextCreate(IOSurfaceRef surface, size_t width, size_t height, size_t bitsPerComponent, size_t bytesPerElement, CGColorSpaceRef colorSpace, CGBitmapInfo bitmapInfo)
{
    (void)bytesPerElement;
    if (IOSurfaceLock(surface, 0, NULL) != 0)
        return NULL;
    void *base = IOSurfaceGetBaseAddress(surface);
    size_t bpr = IOSurfaceGetBytesPerRow(surface);
    CGContextRef ctx = CGBitmapContextCreate(base, width, height, bitsPerComponent, bpr, colorSpace, bitmapInfo);
    if (!ctx)
        IOSurfaceUnlock(surface, 0, NULL);
    return ctx;
}
CGImageRef CGIOSurfaceContextCreateImage(CGContextRef context) { return CGBitmapContextCreateImage(context); }
CGImageRef CGIOSurfaceContextCreateImageReference(CGContextRef context) { return CGBitmapContextCreateImage(context); }
CGColorSpaceRef CGIOSurfaceContextGetColorSpace(CGContextRef context) { return CGBitmapContextGetColorSpace(context); }
void CGIOSurfaceContextSetDisplayMask(CGContextRef context, uint32_t mask) { (void)context; (void)mask; }

/* ---------- CoreText SPI over 10.6 CT ---------- */
const void *CTFontCopyGlyphCoverageForFeature(CTFontRef font, CFDictionaryRef feature) { (void)font; (void)feature; return NULL; }
CTFontRef CTFontCopyPhysicalFont(CTFontRef font) { return (CTFontRef)CFRetain(font); }
CTFontRef CTFontCreateForCharactersWithLanguage(CTFontRef font, const UniChar *characters, CFIndex length, CFStringRef language, CFIndex *shapedLength)
{
    (void)language;
    CFStringRef string = CFStringCreateWithCharacters(NULL, characters, length);
    CTFontRef result = CTFontCreateForString(font, string, CFRangeMake(0, length));
    CFRelease(string);
    if (shapedLength)
        *shapedLength = length;
    return result;
}
CTFontDescriptorRef CTFontDescriptorCreateForCSSFamily(CFStringRef family, CFStringRef language)
{
    (void)language;
    CFStringRef keys[] = { kCTFontFamilyNameAttribute };
    const void *values[] = { family };
    CFDictionaryRef attributes = CFDictionaryCreate(NULL, (const void **)keys, values, 1, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CTFontDescriptorRef descriptor = CTFontDescriptorCreateWithAttributes(attributes);
    CFRelease(attributes);
    return descriptor;
}
CTFontDescriptorRef CTFontDescriptorCreateLastResort(void)
{
    CTFontRef font = CTFontCreateWithName(CFSTR(".LastResort"), 12, NULL);
    CTFontDescriptorRef descriptor = CTFontCopyFontDescriptor(font);
    CFRelease(font);
    return descriptor;
}
bool CTFontDescriptorIsSystemUIFont(CTFontDescriptorRef descriptor) { (void)descriptor; return false; }
void CTFontGetUnsummedAdvancesForGlyphsAndStyle(CTFontRef font, CTFontOrientation orientation, int renderingStyle, const CGGlyph *glyphs, CGSize *advances, CFIndex count)
{ (void)renderingStyle; CTFontGetAdvancesForGlyphs(font, orientation, glyphs, advances, count); }
bool CTFontGetVerticalGlyphsForCharacters(CTFontRef font, const UniChar *characters, CGGlyph *glyphs, CFIndex count)
{ (void)font; (void)characters; (void)glyphs; (void)count; return false; }
bool CTFontIsAppleColorEmoji(CTFontRef font)
{
    CFStringRef family = CTFontCopyFamilyName(font);
    bool result = family && CFEqual(family, CFSTR("Apple Color Emoji"));
    if (family) CFRelease(family);
    return result;
}
CFArrayRef CTFontManagerCreateFontDescriptorsFromData(CFDataRef data) { (void)data; return NULL; }
void CTParagraphStyleSetCompositionLanguage(CTParagraphStyleRef style, int language) { (void)style; (void)language; }
void CTRunGetBaseAdvancesAndOrigins(CTRunRef run, CFRange range, CGSize *advances, CGPoint *origins)
{
    if (advances)
        CTRunGetAdvances(run, range, advances);
    if (origins)
        CTRunGetPositions(run, range, origins);
}
typedef const UniChar *(*WK610UniCharProviderCallback)(CFIndex stringIndex, CFIndex *charCount, CFDictionaryRef *attributes, void *refCon);
typedef void (*WK610UniCharDisposeCallback)(const UniChar *chars, void *refCon);
CTTypesetterRef CTTypesetterCreateWithUniCharProviderAndOptions(WK610UniCharProviderCallback callback, WK610UniCharDisposeCallback dispose, void *refCon, CFDictionaryRef options)
{
    CFMutableStringRef string = CFStringCreateMutable(NULL, 0);
    CFMutableArrayRef fragmentAttributes = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks);
    CFMutableArrayRef fragmentLengths = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks);
    CFIndex index = 0;
    for (;;) {
        CFIndex count = 0;
        CFDictionaryRef attributes = NULL;
        const UniChar *fragment = callback(index, &count, &attributes, refCon);
        if (!fragment || count <= 0) {
            if (fragment && dispose)
                dispose(fragment, refCon);
            break;
        }
        CFStringRef part = CFStringCreateWithCharacters(NULL, fragment, count);
        CFStringAppend(string, part);
        CFRelease(part);
        CFArrayAppendValue(fragmentAttributes, attributes ? attributes : kCFNull);
        CFNumberRef len = CFNumberCreate(NULL, kCFNumberCFIndexType, &count);
        CFArrayAppendValue(fragmentLengths, len);
        CFRelease(len);
        if (dispose)
            dispose(fragment, refCon);
        index += count;
    }
    CFMutableAttributedStringRef attributed = CFAttributedStringCreateMutable(NULL, 0);
    CFAttributedStringReplaceString(attributed, CFRangeMake(0, 0), string);
    CFIndex position = 0;
    CFIndex n = CFArrayGetCount(fragmentAttributes);
    for (CFIndex i = 0; i < n; ++i) {
        CFDictionaryRef attributes = (CFDictionaryRef)CFArrayGetValueAtIndex(fragmentAttributes, i);
        CFNumberRef lenNum = (CFNumberRef)CFArrayGetValueAtIndex(fragmentLengths, i);
        CFIndex len = 0;
        CFNumberGetValue(lenNum, kCFNumberCFIndexType, &len);
        if (attributes && attributes != kCFNull && len > 0) {
            CFIndex keyCount = CFDictionaryGetCount(attributes);
            const void **keys = (const void **)malloc(sizeof(void *) * (size_t)keyCount);
            CFDictionaryGetKeysAndValues(attributes, keys, NULL);
            for (CFIndex k = 0; k < keyCount; ++k)
                CFAttributedStringSetAttribute(attributed, CFRangeMake(position, len), (CFStringRef)keys[k], CFDictionaryGetValue(attributes, keys[k]));
            free(keys);
        }
        position += len;
    }
    CTTypesetterRef typesetter = CTTypesetterCreateWithAttributedStringAndOptions(attributed, options);
    CFRelease(attributed);
    CFRelease(fragmentAttributes);
    CFRelease(fragmentLengths);
    CFRelease(string);
    return typesetter;
}

/* WK610 round 3: CGContextDrawConicGradient is 10.10+. Conic gradients are
   not rendered on 10.6 v1 (no-op); the caller's clip/fill state is untouched. */
void CGContextDrawConicGradient(CGContextRef context, CGGradientRef gradient, CGPoint center, CGFloat angle)
{ (void)context; (void)gradient; (void)center; (void)angle; }

/* WK610: _NSRecommendedScrollerStyle is AppKit SPI absent on 10.6;
   the recommended style there is always legacy (0). */
long _NSRecommendedScrollerStyle(void) { return 0; }
