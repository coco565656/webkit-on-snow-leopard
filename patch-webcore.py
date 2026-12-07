from pathlib import Path
import sys

root = Path(sys.argv[1])
source = root / "Source/WebCore/platform/cocoa/ParentalControlsContentFilter.mm"
code = source.read_text()
anchor = "    if (!canHandleResponse(response) || !enabled()) {"
replacement = """#if PLATFORM(MAC) && __MAC_OS_X_VERSION_MIN_REQUIRED < 1070
    // Snow Leopard's WebContentAnalysis predates WebFilterEvaluator.
    // Never send HTTPS content through this unimplemented filter for
    // an account with managed web-filter settings.
    if (canHandleResponse(response)) {
        NSString *domain = @"com.apple.familycontrols.contentfilter";
        NSString *preferences = [NSString stringWithFormat:@"/Library/Managed Preferences/%@/%@.plist", NSUserName(), domain];
        BOOL managed = [[NSFileManager defaultManager] fileExistsAtPath:preferences]
            || CFPreferencesAppValueIsForced(CFSTR("useContentFilter"), (CFStringRef)domain);
        if (managed) {
            static const char message[] = "<!doctype html><title>Website restricted</title>"
                "<p>HTTPS is unavailable with this account's web content restrictions.</p>";
            m_replacementData = [NSData dataWithBytes:message length:sizeof(message) - 1];
            m_state = State::Blocked;
        } else
            m_state = State::Allowed;
        return;
    }
#endif

""" + anchor
if replacement not in code:
    if code.count(anchor) != 1:
        raise SystemExit("Cannot locate expected response filter in " + str(source))
    source.write_text(code.replace(anchor, replacement))

source = root / "Source/WebCore/platform/network/mac/WebCoreURLResponse.mm"
code = source.read_text()
anchor = "    if ([[[newRequest URL] scheme] isEqualToString:[[currentRequest URL] scheme]] && ![newRequest _schemeWasUpgradedDueToDynamicHSTS])"
replacement = """    // Dynamic HSTS metadata was added after Snow Leopard.
    BOOL upgraded = [newRequest respondsToSelector:@selector(_schemeWasUpgradedDueToDynamicHSTS)]
        && [newRequest _schemeWasUpgradedDueToDynamicHSTS];
    if ([[[newRequest URL] scheme] isEqualToString:[[currentRequest URL] scheme]] && !upgraded)"""
if replacement not in code:
    if code.count(anchor) != 1:
        raise SystemExit("Cannot locate expected redirect helper in " + str(source))
    source.write_text(code.replace(anchor, replacement))

source = root / "Source/WebCore/platform/network/cocoa/NetworkStorageSessionCocoa.mm"
code = source.read_text()
changes = [
    (
        "void NetworkStorageSession::flushCookieStore()\n{\n"
        "    ASSERT(hasProcessPrivilege(ProcessPrivilege::CanAccessRawCookies));\n"
        "    [nsCookieStorage() _saveCookies];",
        "void NetworkStorageSession::flushCookieStore()\n{\n"
        "    ASSERT(hasProcessPrivilege(ProcessPrivilege::CanAccessRawCookies));\n"
        "    if ([nsCookieStorage() respondsToSelector:@selector(_saveCookies)])\n"
        "        [nsCookieStorage() _saveCookies];",
    ),
    (
        "    return [[[NSHTTPCookieStorage alloc] _initWithCFHTTPCookieStorage:cfCookieStorage.get()] autorelease];",
        "    if (![NSHTTPCookieStorage instancesRespondToSelector:@selector(_initWithCFHTTPCookieStorage:)])\n"
        "        return nil;\n"
        "    return [[[NSHTTPCookieStorage alloc] _initWithCFHTTPCookieStorage:cfCookieStorage.get()] autorelease];",
    ),
    (
        """    if (!cookieStorage) {
        RELEASE_ASSERT(!m_isInMemoryCookieStore);
        cookieStorage = _CFHTTPCookieStorageGetDefault(kCFAllocatorDefault);
    }

    // FIXME: Stop creating""",
        """    if (![NSHTTPCookieStorage instancesRespondToSelector:@selector(_initWithCFHTTPCookieStorage:)]) {
        // The default 10.6 storage has a public Foundation wrapper. An
        // isolated storage session must never fall back to this shared jar.
        NSHTTPCookieStorage *shared = [NSHTTPCookieStorage sharedHTTPCookieStorage];
        if (m_isInMemoryCookieStore || (cookieStorage && cookieStorage != [shared _cookieStorage]))
            return nil;
        NSHTTPCookieAcceptPolicy policy = [shared cookieAcceptPolicy];
        if (policy == NSHTTPCookieAcceptPolicyNever)
            return nil;
        if (policy != NSHTTPCookieAcceptPolicyAlways && ![[url host] isEqualToString:[firstParty host]])
            return nil;
        return [shared cookiesForURL:url];
    }
    if (!cookieStorage) {
        RELEASE_ASSERT(!m_isInMemoryCookieStore);
        cookieStorage = _CFHTTPCookieStorageGetDefault(kCFAllocatorDefault);
    }

    // FIXME: Stop creating""",
    ),
    (
        """#if PLATFORM(MAC)
    NSArray *unfilteredCookies = [NSHTTPCookie _parsedCookiesWithResponseHeaderFields:headerFields forURL:cookieURL];
#else
    NSArray *unfilteredCookies = [NSHTTPCookie cookiesWithResponseHeaderFields:headerFields forURL:cookieURL];
#endif""",
        """#if PLATFORM(MAC)
    NSArray *unfilteredCookies = [NSHTTPCookie respondsToSelector:@selector(_parsedCookiesWithResponseHeaderFields:forURL:)]
        ? [NSHTTPCookie _parsedCookiesWithResponseHeaderFields:headerFields forURL:cookieURL]
        : [NSHTTPCookie cookiesWithResponseHeaderFields:headerFields forURL:cookieURL];
#else
    NSArray *unfilteredCookies = [NSHTTPCookie cookiesWithResponseHeaderFields:headerFields forURL:cookieURL];
#endif""",
    ),
]
for anchor, replacement in changes:
    if replacement not in code:
        if code.count(anchor) != 1:
            raise SystemExit(f"Expected one occurrence in {source}, found {code.count(anchor)}: {anchor[:200]!r}")
        code = code.replace(anchor, replacement)
source.write_text(code)


def replace(relative_path, *replacements):
    path = root / relative_path
    original = path.read_text()
    current = original
    for before, after in replacements:
        if after in current:
            continue
        if current.count(before) != 1:
            raise SystemExit(f"{path}: expected one occurrence of {before!r}")
        current = current.replace(before, after)
    if current != original:
        path.write_text(current)


replace(
    "Source/WebCore/platform/graphics/cocoa/FontCocoa.mm",
    (
        "static void unionBitVectors(BitVector& result, CFBitVectorRef source)\n{\n",
        "static void unionBitVectors(BitVector& result, CFBitVectorRef source)\n{\n"
        "    // A font can lack coverage data for a requested feature.\n"
        "    if (!source)\n"
        "        return;\n",
    ),
    (
        "    RetainPtr<CFArrayRef> features = adoptCF(CTFontCopyFeatures(font));\n"
        "    CFIndex featureCount = CFArrayGetCount(features.get());",
        "    RetainPtr<CFArrayRef> features = adoptCF(CTFontCopyFeatures(font));\n"
        "    if (!features)\n"
        "        return nullptr;\n"
        "    CFIndex featureCount = CFArrayGetCount(features.get());",
    ),
)
replace(
    "Source/WebCore/platform/graphics/cocoa/FontCacheCoreText.cpp",
    (
        "static inline void appendOpenTypeFeature(CFMutableArrayRef features, const FontFeature& feature)\n",
        "#if !PLATFORM(MAC) || __MAC_OS_X_VERSION_MIN_REQUIRED >= 101000\n"
        "static inline void appendOpenTypeFeature(CFMutableArrayRef features, const FontFeature& feature)\n",
    ),
    (
        "typedef HashMap<FontTag, int, FourCharacterTagHash, FourCharacterTagHashTraits> FeaturesMap;",
        "#endif\n\n"
        "typedef HashMap<FontTag, int, FourCharacterTagHash, FourCharacterTagHashTraits> FeaturesMap;",
    ),
    (
        "            if (fontType.openTypeShaping)\n"
        "                appendOpenTypeFeature(featureArray.get(), feature);\n"
        "        }\n"
        "        CFDictionaryAddValue(attributes.get(), kCTFontFeatureSettingsAttribute, featureArray.get());",
        "#if !PLATFORM(MAC) || __MAC_OS_X_VERSION_MIN_REQUIRED >= 101000\n"
        "            if (fontType.openTypeShaping)\n"
        "                appendOpenTypeFeature(featureArray.get(), feature);\n"
        "#endif\n"
        "        }\n"
        "        // Snow Leopard Core Text expects numeric AAT feature identifiers.\n"
        "        if (CFArrayGetCount(featureArray.get()))\n"
        "            CFDictionaryAddValue(attributes.get(), kCTFontFeatureSettingsAttribute, featureArray.get());",
    ),
)
replace(
    "Source/WebCore/platform/mac/ThemeMac.mm",
    (
        "        [(NSButtonCell*)cell _setState:newState animated:useAnimation];",
        "        if ([cell respondsToSelector:@selector(_setState:animated:)])\n"
        "            [(NSButtonCell*)cell _setState:newState animated:useAnimation];\n"
        "        else\n"
        "            [cell setState:newState];",
    ),
    (
        "    if (states & ControlStates::PresentingState)\n"
        "        [(NSButtonCell*)cell _setHighlighted:YES animated:NO];",
        "    if (states & ControlStates::PresentingState) {\n"
        "        if ([cell respondsToSelector:@selector(_setHighlighted:animated:)])\n"
        "            [(NSButtonCell*)cell _setHighlighted:YES animated:NO];\n"
        "        else\n"
        "            [cell setHighlighted:YES];\n"
        "    }",
    ),
)
replace(
    "Source/WebCore/platform/graphics/cocoa/GraphicsContextCocoa.mm",
    (
        "static bool drawFocusRingAtTime(CGContextRef context, NSTimeInterval timeOffset, const Color& color)\n{\n",
        "static bool drawFocusRingAtTime(CGContextRef context, NSTimeInterval timeOffset, const Color& color)\n{\n"
        "#if PLATFORM(MAC) && __MAC_OS_X_VERSION_MIN_REQUIRED < 1070\n"
        "    UNUSED_PARAM(timeOffset);\n"
        "    // Snow Leopard cannot render the focus ring style used by this WebCore.\n"
        "    CGContextStateSaver stateSaver(context);\n"
        "    if (color.isValid())\n"
        "        CGContextSetStrokeColorWithColor(context, cachedCGColor(color));\n"
        "    else\n"
        "        CGContextSetRGBStrokeColor(context, 0.25, 0.52, 0.94, 1);\n"
        "    CGContextSetLineWidth(context, 2);\n"
        "    CGContextStrokePath(context);\n"
        "    return false;\n"
        "#else\n",
    ),
    (
        "    return needsRepaint;\n}\n\ninline static void drawFocusRing",
        "    return needsRepaint;\n#endif\n}\n\ninline static void drawFocusRing",
    ),
)
replace(
    "Source/WebCore/html/DOMURL.idl",
    ("    USVString toJSON();", "    USVString toJSON();\n    static boolean canParse(USVString url, optional USVString base);"),
)
replace(
    "Source/WebCore/html/DOMURL.h",
    ("    ~DOMURL();", "    static bool canParse(const String& url, const String& base);\n    ~DOMURL();"),
)
replace(
    "Source/WebCore/html/DOMURL.cpp",
    (
        "DOMURL::~DOMURL()",
        "bool DOMURL::canParse(const String& url, const String& base)\n"
        "{\n"
        "    if (base.isNull())\n"
        "        return URL { URL { }, url }.isValid();\n"
        "    URL baseURL { URL { }, base };\n"
        "    return baseURL.isValid() && URL { baseURL, url }.isValid();\n"
        "}\n\n"
        "DOMURL::~DOMURL()",
    ),
)
replace(
    "Source/WebCore/html/URLSearchParams.idl",
    ("void delete(USVString name);", "void delete(USVString name, optional USVString value);"),
    ("boolean has(USVString name);", "boolean has(USVString name, optional USVString value);"),
)
replace(
    "Source/WebCore/html/URLSearchParams.h",
    ("void remove(const String& name);", "void remove(const String& name, const String& value = { });"),
    ("bool has(const String& name) const;", "bool has(const String& name, const String& value = { }) const;"),
)
replace(
    "Source/WebCore/html/URLSearchParams.cpp",
    (
        "bool URLSearchParams::has(const String& name) const\n{\n"
        "    for (const auto& pair : m_pairs) {\n"
        "        if (pair.key == name)",
        "bool URLSearchParams::has(const String& name, const String& value) const\n{\n"
        "    for (const auto& pair : m_pairs) {\n"
        "        if (pair.key == name && (value.isNull() || pair.value == value))",
    ),
    (
        "void URLSearchParams::remove(const String& name)\n{\n"
        "    m_pairs.removeAllMatching([&] (const auto& pair) {\n"
        "        return pair.key == name;",
        "void URLSearchParams::remove(const String& name, const String& value)\n{\n"
        "    m_pairs.removeAllMatching([&] (const auto& pair) {\n"
        "        return pair.key == name && (value.isNull() || pair.value == value);",
    ),
)
replace(
    "Source/WebCore/Modules/fetch/FetchHeaders.h",
    (
        "    void fastSet(HTTPHeaderName name, const String& value) { m_headers.set(name, value); }",
        "    void fastSet(HTTPHeaderName name, const String& value) { ++m_updateCounter; m_headers.set(name, value); }",
    ),
    (
        "        Vector<String> m_keys;",
        "        Vector<String> m_keys;\n"
        "        uint64_t m_updateCounter { 0 };",
    ),
    (
        "    void setInternalHeaders(HTTPHeaderMap&& headers) { m_headers = WTFMove(headers); }",
        "    void setInternalHeaders(HTTPHeaderMap&& headers) { ++m_updateCounter; m_headers = WTFMove(headers); }",
    ),
    (
        "    HTTPHeaderMap m_headers;\n};",
        "    HTTPHeaderMap m_headers;\n"
        "    uint64_t m_updateCounter { 0 };\n};",
    ),
)
replace(
    "Source/WebCore/Modules/fetch/FetchHeaders.cpp",
    (
        "ExceptionOr<void> FetchHeaders::append(const String& name, const String& value)\n{\n",
        "ExceptionOr<void> FetchHeaders::append(const String& name, const String& value)\n{\n"
        "    ++m_updateCounter;\n",
    ),
    ("    m_headers.remove(name);", "    ++m_updateCounter;\n    m_headers.remove(name);"),
    ("    m_headers.set(name, normalizedValue);", "    ++m_updateCounter;\n    m_headers.set(name, normalizedValue);"),
    (
        "void FetchHeaders::filterAndFill(const HTTPHeaderMap& headers, Guard guard)\n{\n",
        "void FetchHeaders::filterAndFill(const HTTPHeaderMap& headers, Guard guard)\n{\n"
        "    ++m_updateCounter;\n",
    ),
    (
        "    while (m_currentIndex < m_keys.size()) {",
        "    if (m_updateCounter != m_headers->m_updateCounter) {\n"
        "        m_keys.clear();\n"
        "        m_keys.reserveCapacity(m_headers->m_headers.size());\n"
        "        for (auto& header : m_headers->m_headers)\n"
        "            m_keys.uncheckedAppend(header.key.convertToASCIILowercase());\n"
        "        std::sort(m_keys.begin(), m_keys.end(), WTF::codePointCompareLessThan);\n"
        "        m_updateCounter = m_headers->m_updateCounter;\n"
        "    }\n"
        "    while (m_currentIndex < m_keys.size()) {",
    ),
    (
        "FetchHeaders::Iterator::Iterator(FetchHeaders& headers)\n"
        "    : m_headers(headers)\n{\n",
        "FetchHeaders::Iterator::Iterator(FetchHeaders& headers)\n"
        "    : m_headers(headers)\n"
        "    , m_updateCounter(headers.m_updateCounter)\n{\n",
    ),
)
replace(
    "Source/WebCore/css/DOMCSSNamespace.cpp",
    (
        """static String valueWithoutImportant(const String& value)
{
    if (!value.endsWithIgnoringASCIICase("important"))
        return value;

    String newValue = value;
    int bangIndex = newValue.length() - 9 - 1;
    if (newValue[bangIndex] == ' ')
        bangIndex--;
    newValue = newValue.left(bangIndex);

    return newValue;
}

bool DOMCSSNamespace::supports(Document& document, const String& property, const String& value)
{
    CSSPropertyID propertyID = cssPropertyID(property.stripWhiteSpace());

    if (propertyID == CSSPropertyInvalid)
        return false;

    // CSSParser::parseValue() won't work correctly if !important is present,
    // so just get rid of it. It doesn't matter to supports() if it's actually
    // there or not, provided how it's specified in the value is correct.
    String normalizedValue = value.stripWhiteSpace().simplifyWhiteSpace();
    normalizedValue = valueWithoutImportant(normalizedValue);

    if (normalizedValue.isEmpty())
        return false;

    auto dummyStyle = MutableStyleProperties::create();
    return CSSParser::parseValue(dummyStyle, propertyID, normalizedValue, false, document) != CSSParser::ParseResult::Error;
}""",
        """bool DOMCSSNamespace::supports(Document& document, const String& property, const String& value)
{
    if (property.stripWhiteSpace() != property)
        return false;

    CSSParserContext context(document);
    context.mode = HTMLStandardMode;
    auto propertyID = cssPropertyID(property);
    if (propertyID == CSSPropertyInvalid && isCustomPropertyName(property)) {
        auto dummyStyle = MutableStyleProperties::create();
        return CSSParser::parseCustomPropertyValue(dummyStyle, AtomString { property }, value, false, context) != CSSParser::ParseResult::Error;
    }
    if (propertyID == CSSPropertyInvalid || value.isEmpty())
        return false;

    auto dummyStyle = MutableStyleProperties::create();
    return CSSParser::parseValue(dummyStyle, propertyID, value, false, context) != CSSParser::ParseResult::Error;
}""",
    ),
)
replace(
    "Source/WebCore/css/CSSRevertValue.cpp",
    ('    return "Revert"_s;', '    return "revert"_s;'),
)
replace(
    "Source/WebCore/html/ImageInputType.h",
    (
        "    bool isImageButton() const final;\n",
        "    bool isImageButton() const final;\n"
        "    bool isSubmitButton() const final { return true; }\n",
    ),
)
replace(
    "Source/WebCore/page/RuntimeEnabledFeatures.cpp",
    (
        "RuntimeEnabledFeatures::RuntimeEnabledFeatures()\n{\n",
        "RuntimeEnabledFeatures::RuntimeEnabledFeatures()\n{\n"
        "#if ENABLE(DATALIST_ELEMENT)\n"
        "    m_isDataListElementEnabled = true;\n"
        "#endif\n",
    ),
)
replace(
    "Source/WebCore/dom/Document.cpp",
    (
        """static inline bool isValidHTMLElementName(const AtomString& localName)
{
    return Document::isValidName(localName);
}

static inline bool isValidHTMLElementName(const QualifiedName& name)
{
    return Document::isValidName(name.localName());
}""",
        """// DOM element names are distinct from the XML Name production.
static bool isValidDOMElementName(StringView name)
{
    if (name.isEmpty())
        return false;

    auto first = name[0];
    if (isASCIIAlpha(first)) {
        for (unsigned i = 1; i < name.length(); ++i) {
            auto character = name[i];
            if (!character || isHTMLSpace(character) || character == '/' || character == '>')
                return false;
        }
        return true;
    }

    if (first != ':' && first != '_' && isASCII(first))
        return false;
    for (unsigned i = 1; i < name.length(); ++i) {
        auto character = name[i];
        if (isASCII(character) && !isASCIIAlphanumeric(character) && character != '-'
            && character != '.' && character != ':' && character != '_')
            return false;
    }
    return true;
}

static inline bool isValidHTMLElementName(const AtomString& localName)
{
    return isValidDOMElementName(localName);
}

static inline bool isValidHTMLElementName(const QualifiedName& name)
{
    return isValidDOMElementName(name.localName());
}""",
    ),
    (
        """    if (!isValidName(name))
        return Exception { InvalidCharacterError };

    return createElement(QualifiedName(nullAtom(), name, nullAtom()), false);""",
        """    if (!isValidDOMElementName(name))
        return Exception { InvalidCharacterError };

    return createElement(QualifiedName(nullAtom(), name, nullAtom()), false);""",
    ),
)
