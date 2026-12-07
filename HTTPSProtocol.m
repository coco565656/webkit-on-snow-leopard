#import <Foundation/Foundation.h>
#import <CoreServices/CoreServices.h>
#import <curl/curl.h>
#import <pthread.h>

#if defined(WK610_TIGER_BROWSER)
static NSString *const WKFailingURLKey = @"NSErrorFailingURLKey";
enum {
    WKDataLengthExceedsMaximum = -1103,
    WKRequestBodyStreamExhausted = -1021,
    WKCannotParseResponse = -1017
};

@interface NSHTTPURLResponse (WKTigerResponse)
- (id)initWithURL:(NSURL *)url statusCode:(int)code headerFields:(NSDictionary *)headers requestTime:(NSTimeInterval)time;
@end
#else
#define WKFailingURLKey NSURLErrorFailingURLErrorKey
#define WKDataLengthExceedsMaximum NSURLErrorDataLengthExceedsMaximum
#define WKRequestBodyStreamExhausted kCFURLErrorRequestBodyStreamExhausted
#define WKCannotParseResponse NSURLErrorCannotParseResponse

typedef struct _CFURLResponse *CFURLResponseRef;
extern CFURLResponseRef CFURLResponseCreateWithHTTPResponse(CFAllocatorRef, CFURLRef,
    CFHTTPMessageRef, CFIndex cacheStoragePolicy);

@interface NSURLResponse (WKBrowserCFNetwork)
+ (NSURLResponse *)_responseWithCFURLResponse:(CFURLResponseRef)response;
@end

#endif

@interface WKHTTPSProtocol : NSURLProtocol {
#if defined(WK610_TIGER_BROWSER)
    CFRunLoopRef _callbackLoop;
    CFRunLoopSourceRef _callbackSource;
    NSArray *_pendingResult;
#else
    NSThread *_callbackThread;
    NSArray *_callbackModes;
#endif
    BOOL _stopped;
}
- (BOOL)isStopped;
- (void)transfer;
- (void)deliver:(NSArray *)result;
#if defined(WK610_TIGER_BROWSER)
- (void)deliverPendingResult;
#endif
@end

#if defined(WK610_TIGER_BROWSER)
static NSMutableArray *transferQueue;
static pthread_mutex_t transferLock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t transferReady = PTHREAD_COND_INITIALIZER;

@interface WKTigerHTTPSWorker : NSObject
+ (void)work:(id)unused;
@end

@implementation WKTigerHTTPSWorker
+ (void)work:(id)unused
{
    while (YES) {
        pthread_mutex_lock(&transferLock);
        while (![transferQueue count])
            pthread_cond_wait(&transferReady, &transferLock);
        WKHTTPSProtocol *protocol = [[transferQueue objectAtIndex:0] retain];
        [transferQueue removeObjectAtIndex:0];
        pthread_mutex_unlock(&transferLock);
        NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
        [protocol transfer];
        [protocol release];
        [pool drain];
    }
}
@end

static const void *retainProtocol(const void *object)
{
    return [(id)object retain];
}

static void releaseProtocol(const void *object)
{
    [(id)object release];
}

static void deliverOnCallbackLoop(void *object)
{
    WKHTTPSProtocol *protocol = [(WKHTTPSProtocol *)object retain];
    [protocol deliverPendingResult];
    [protocol release];
}
#else
static NSOperationQueue *transferQueue;
#endif
static pthread_key_t transferHandleKey;

static void cleanupHandle(void *handle)
{
    curl_easy_cleanup(handle);
}

static CURL *transferHandle(void)
{
    CURL *handle = pthread_getspecific(transferHandleKey);
    if (handle)
        return handle;
    handle = curl_easy_init();
    if (handle && pthread_setspecific(transferHandleKey, handle) != 0) {
        curl_easy_cleanup(handle);
        return NULL;
    }
    return handle;
}

BOOL WKRegisterHTTPS(void)
{
    if (curl_global_init(CURL_GLOBAL_DEFAULT) != CURLE_OK
        || pthread_key_create(&transferHandleKey, cleanupHandle) != 0)
        return NO;
#if defined(WK610_TIGER_BROWSER)
    transferQueue = [[NSMutableArray alloc] init];
    for (unsigned index = 0; index < 8; ++index)
        [NSThread detachNewThreadSelector:@selector(work:) toTarget:[WKTigerHTTPSWorker class] withObject:nil];
#else
    transferQueue = [[NSOperationQueue alloc] init];
    [transferQueue setMaxConcurrentOperationCount:8];
#endif
    return [NSURLProtocol registerClass:[WKHTTPSProtocol class]];
}

typedef struct {
    NSMutableData *header;
    NSMutableData *body;
} Transfer;

static size_t collectHeader(char *bytes, size_t size, size_t count, void *context)
{
    Transfer *transfer = context;
    size_t length = size * count;
    if (length >= 5 && !memcmp(bytes, "HTTP/", 5))
        [transfer->header setLength:0];
    size_t currentLength = [transfer->header length];
    const char *currentBytes = [transfer->header bytes];
    if (currentLength >= 4 && !memcmp(currentBytes + currentLength - 4, "\r\n\r\n", 4))
        return length;
    if (length > 128 * 1024 - currentLength)
        return 0;
    [transfer->header appendBytes:bytes length:length];
    return length;
}

static size_t collectBody(char *bytes, size_t size, size_t count, void *context)
{
    Transfer *transfer = context;
    size_t length = size * count;
    if (length > 32 * 1024 * 1024 - [transfer->body length])
        return 0;
    [transfer->body appendBytes:bytes length:length];
    return length;
}

static int checkCancellation(void *context, curl_off_t a, curl_off_t b, curl_off_t c, curl_off_t d)
{
    return [(WKHTTPSProtocol *)context isStopped];
}

static NSError *requestError(NSURL *url, long code)
{
    return [NSError errorWithDomain:NSURLErrorDomain code:code
        userInfo:[NSDictionary dictionaryWithObject:url forKey:WKFailingURLKey]];
}

static long errorCode(CURLcode result)
{
    switch (result) {
        case CURLE_OPERATION_TIMEDOUT: return NSURLErrorTimedOut;
        case CURLE_COULDNT_RESOLVE_HOST: return NSURLErrorCannotFindHost;
        case CURLE_COULDNT_CONNECT: return NSURLErrorCannotConnectToHost;
        case CURLE_PEER_FAILED_VERIFICATION: return NSURLErrorServerCertificateUntrusted;
        case CURLE_SSL_CONNECT_ERROR:
        case CURLE_SSL_CACERT_BADFILE: return NSURLErrorSecureConnectionFailed;
        case CURLE_WRITE_ERROR: return WKDataLengthExceedsMaximum;
        default: return NSURLErrorNetworkConnectionLost;
    }
}

static BOOL sameOrigin(NSURL *a, NSURL *b)
{
    return [[a scheme] caseInsensitiveCompare:[b scheme]] == NSOrderedSame
        && [[a host] caseInsensitiveCompare:[b host]] == NSOrderedSame
        && ([[a port] intValue] ?: 443) == ([[b port] intValue] ?: 443);
}

@implementation WKHTTPSProtocol

+ (BOOL)canInitWithRequest:(NSURLRequest *)request
{
    return [[[[request URL] scheme] lowercaseString] isEqualToString:@"https"];
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request
{
    return request;
}

- (void)startLoading
{
#if defined(WK610_TIGER_BROWSER)
    _callbackLoop = (CFRunLoopRef)CFRetain(CFRunLoopGetCurrent());
    CFRunLoopSourceContext context = { 0, self, retainProtocol, releaseProtocol, NULL, NULL, NULL, NULL, NULL, deliverOnCallbackLoop };
    _callbackSource = CFRunLoopSourceCreate(NULL, 0, &context);
    if (!_callbackSource) {
        [[self client] URLProtocol:self didFailWithError:requestError([[self request] URL], NSURLErrorUnknown)];
        return;
    }
    CFRunLoopAddSource(_callbackLoop, _callbackSource, kCFRunLoopCommonModes);
    CFStringRef mode = CFRunLoopCopyCurrentMode(_callbackLoop);
    if (mode) {
        CFRunLoopAddSource(_callbackLoop, _callbackSource, mode);
        CFRelease(mode);
    }
    pthread_mutex_lock(&transferLock);
    [transferQueue addObject:self];
    pthread_cond_signal(&transferReady);
    pthread_mutex_unlock(&transferLock);
#else
    _callbackThread = [[NSThread currentThread] retain];
    NSString *mode = [[NSRunLoop currentRunLoop] currentMode];
    _callbackModes = [[NSArray alloc] initWithObjects:NSDefaultRunLoopMode,
        NSRunLoopCommonModes, mode, nil];
    NSInvocationOperation *operation = [[NSInvocationOperation alloc]
        initWithTarget:self selector:@selector(transfer) object:nil];
    [transferQueue addOperation:operation];
    [operation release];
#endif
}

- (void)stopLoading
{
    @synchronized (self) {
        _stopped = YES;
#if defined(WK610_TIGER_BROWSER)
        if (_callbackSource) {
            CFRunLoopSourceInvalidate(_callbackSource);
            CFRelease(_callbackSource);
            _callbackSource = NULL;
        }
        [_pendingResult release];
        _pendingResult = nil;
#endif
    }
}

- (BOOL)isStopped
{
    @synchronized (self) { return _stopped; }
}

- (void)dealloc
{
#if defined(WK610_TIGER_BROWSER)
    if (_callbackLoop)
        CFRelease(_callbackLoop);
#else
    [_callbackThread release];
    [_callbackModes release];
#endif
    [super dealloc];
}

- (void)transfer
{
    if ([self isStopped])
        return;
    NSURLRequest *request = [self request];
    NSURL *url = [request URL];
    NSData *upload = [request HTTPBody];
    NSString *certificateFile = [[NSBundle mainBundle] pathForResource:@"cacert" ofType:@"pem"];
    NSError *error = nil;
    NSHTTPURLResponse *response = nil;
    NSArray *cookies = nil;
    Transfer transfer = { [NSMutableData data], [NSMutableData data] };
    CURL *curl = transferHandle();

    if ([request HTTPBodyStream] && !upload)
        error = requestError(url, WKRequestBodyStreamExhausted);
    else if (!curl || !certificateFile)
        error = requestError(url, NSURLErrorSecureConnectionFailed);
    else {
        struct curl_slist *headers = NULL;
        NSDictionary *fields = [request allHTTPHeaderFields];
        NSCharacterSet *lineBreaks = [NSCharacterSet characterSetWithCharactersInString:@"\r\n"];
        NSEnumerator *keys = [fields keyEnumerator];
        NSString *key;
        while ((key = [keys nextObject])) {
            NSString *name = [key lowercaseString];
            if ([name isEqualToString:@"host"] || [name isEqualToString:@"content-length"]
                || [name isEqualToString:@"transfer-encoding"] || [name isEqualToString:@"accept-encoding"]
                || [name isEqualToString:@"proxy-authorization"])
                continue;
            NSString *value = [fields objectForKey:key];
            if ([key rangeOfCharacterFromSet:lineBreaks].location != NSNotFound
                || [value rangeOfCharacterFromSet:lineBreaks].location != NSNotFound)
                continue;
            NSString *header = [NSString stringWithFormat:@"%@: %@", key, value];
            struct curl_slist *appended = curl_slist_append(headers, [header UTF8String]);
            if (!appended) {
                error = requestError(url, NSURLErrorUnknown);
                break;
            }
            headers = appended;
        }

        NSHTTPCookieStorage *storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
        NSURL *firstParty = [request mainDocumentURL] ?: url;
        NSHTTPCookieAcceptPolicy policy = [storage cookieAcceptPolicy];
        BOOL allowCookies = [request HTTPShouldHandleCookies] && policy != NSHTTPCookieAcceptPolicyNever
            && (policy == NSHTTPCookieAcceptPolicyAlways || sameOrigin(url, firstParty));
        if (allowCookies && ![request valueForHTTPHeaderField:@"Cookie"]) {
            NSDictionary *cookieHeaders = [NSHTTPCookie requestHeaderFieldsWithCookies:[storage cookiesForURL:url]];
            curl_easy_setopt(curl, CURLOPT_COOKIE, [[cookieHeaders objectForKey:@"Cookie"] UTF8String]);
        }

        NSString *method = [request HTTPMethod] ?: @"GET";
        CURLcode setup = CURLE_OK;
#define SET_OPTION(option, value) do { \
    if (setup == CURLE_OK) \
        setup = curl_easy_setopt(curl, option, value); \
} while (0)
        SET_OPTION(CURLOPT_URL, [[url absoluteString] UTF8String]);
        SET_OPTION(CURLOPT_PROTOCOLS_STR, "https");
        SET_OPTION(CURLOPT_FOLLOWLOCATION, 0L);
        SET_OPTION(CURLOPT_MAXCONNECTS, 8L);
        SET_OPTION(CURLOPT_DISALLOW_USERNAME_IN_URL, 1L);
        SET_OPTION(CURLOPT_PROXY, "");
        SET_OPTION(CURLOPT_SSL_VERIFYPEER, 1L);
        SET_OPTION(CURLOPT_SSL_VERIFYHOST, 2L);
        SET_OPTION(CURLOPT_SSLVERSION, CURL_SSLVERSION_TLSv1_2);
        SET_OPTION(CURLOPT_CAINFO, [certificateFile fileSystemRepresentation]);
        SET_OPTION(CURLOPT_NOSIGNAL, 1L);
        SET_OPTION(CURLOPT_CONNECTTIMEOUT, 15L);
        NSTimeInterval timeout = [request timeoutInterval];
        SET_OPTION(CURLOPT_TIMEOUT_MS, (long)(1000 * MIN(MAX(timeout, 1), 120)));
        SET_OPTION(CURLOPT_ACCEPT_ENCODING, "");
        SET_OPTION(CURLOPT_HTTPHEADER, headers);
        if ([method isEqualToString:@"HEAD"])
            SET_OPTION(CURLOPT_NOBODY, 1L);
        else if (upload || [method isEqualToString:@"POST"]) {
            SET_OPTION(CURLOPT_POSTFIELDSIZE_LARGE, (curl_off_t)[upload length]);
            SET_OPTION(CURLOPT_POSTFIELDS, [upload length] ? [upload bytes] : "");
        }
        SET_OPTION(CURLOPT_CUSTOMREQUEST, [method UTF8String]);
        SET_OPTION(CURLOPT_HEADERFUNCTION, collectHeader);
        SET_OPTION(CURLOPT_HEADERDATA, &transfer);
        SET_OPTION(CURLOPT_WRITEFUNCTION, collectBody);
        SET_OPTION(CURLOPT_WRITEDATA, &transfer);
        SET_OPTION(CURLOPT_NOPROGRESS, 0L);
        SET_OPTION(CURLOPT_XFERINFOFUNCTION, checkCancellation);
        SET_OPTION(CURLOPT_XFERINFODATA, self);

#undef SET_OPTION
        if (setup != CURLE_OK)
            error = requestError(url, errorCode(setup));

        if (!error) {
            CURLcode code = curl_easy_perform(curl);
            if (code != CURLE_OK)
                error = requestError(url, errorCode(code));
        }
        curl_slist_free_all(headers);

        if (!error && ![self isStopped]) {
            CFHTTPMessageRef message = CFHTTPMessageCreateEmpty(NULL, false);
            if (CFHTTPMessageAppendBytes(message, [transfer.header bytes], [transfer.header length])
                && CFHTTPMessageIsHeaderComplete(message)) {
                if (allowCookies) {
                    NSDictionary *responseHeaders = [(NSDictionary *)CFHTTPMessageCopyAllHeaderFields(message) autorelease];
                    cookies = [NSHTTPCookie cookiesWithResponseHeaderFields:responseHeaders forURL:url];
                }
                CFHTTPMessageSetHeaderFieldValue(message, CFSTR("Content-Encoding"), NULL);
                CFHTTPMessageSetHeaderFieldValue(message, CFSTR("Transfer-Encoding"), NULL);
                if (![method isEqualToString:@"HEAD"] && CFHTTPMessageGetResponseStatusCode(message) != 304) {
                    NSString *length = [NSString stringWithFormat:@"%lu", (unsigned long)[transfer.body length]];
                    CFHTTPMessageSetHeaderFieldValue(message, CFSTR("Content-Length"), (CFStringRef)length);
                }
#if defined(WK610_TIGER_BROWSER)
                NSDictionary *headers = [(NSDictionary *)CFHTTPMessageCopyAllHeaderFields(message) autorelease];
                response = [[[NSHTTPURLResponse alloc] initWithURL:url
                    statusCode:(int)CFHTTPMessageGetResponseStatusCode(message)
                    headerFields:headers requestTime:[NSDate timeIntervalSinceReferenceDate]] autorelease];
#else
                CFURLResponseRef cfResponse = CFURLResponseCreateWithHTTPResponse(NULL, (CFURLRef)url,
                    message, NSURLCacheStorageNotAllowed);
                if (cfResponse) {
                    response = (NSHTTPURLResponse *)[NSURLResponse _responseWithCFURLResponse:cfResponse];
                    CFRelease(cfResponse);
                }
#endif
            }
            CFRelease(message);
            if (!response)
                error = requestError(url, WKCannotParseResponse);
        }
    }
    if (curl)
        curl_easy_reset(curl);
    if ([self isStopped])
        return;
    if (getenv("WK_BROWSER_TRACE")) {
        NSLog(@"WKHTTPS %@%@ status=%ld error=%ld bytes=%lu type=%@", [url host], [url path],
            (long)[response statusCode], (long)[error code],
            (unsigned long)[transfer.body length], [response MIMEType]);
    }
    NSArray *result = error ? [NSArray arrayWithObject:error] :
        [NSArray arrayWithObjects:response, transfer.body, cookies ?: [NSArray array], nil];
#if defined(WK610_TIGER_BROWSER)
    @synchronized (self) {
        if (_callbackSource) {
            _pendingResult = [result retain];
            CFRunLoopSourceSignal(_callbackSource);
            CFRunLoopWakeUp(_callbackLoop);
        }
    }
#else
    [self performSelector:@selector(deliver:) onThread:_callbackThread withObject:result
        waitUntilDone:NO modes:_callbackModes];
#endif
}

#if defined(WK610_TIGER_BROWSER)
- (void)deliverPendingResult
{
    NSArray *result;
    @synchronized (self) {
        result = [_pendingResult autorelease];
        _pendingResult = nil;
        if (_callbackSource) {
            CFRunLoopSourceInvalidate(_callbackSource);
            CFRelease(_callbackSource);
            _callbackSource = NULL;
        }
    }
    if (result)
        [self deliver:result];
}
#endif

- (void)deliver:(NSArray *)result
{
    if ([self isStopped])
        return;
    id<NSURLProtocolClient> client = [self client];
    if ([result count] == 1) {
        [client URLProtocol:self didFailWithError:[result objectAtIndex:0]];
        return;
    }
    NSHTTPURLResponse *response = [result objectAtIndex:0];
    NSURLRequest *request = [self request];
    NSURL *url = [request URL];
    NSArray *cookies = [result objectAtIndex:2];
    if ([cookies count]) {
        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookies:cookies
            forURL:url mainDocumentURL:[request mainDocumentURL] ?: url];
    }
    long status = [response statusCode];
    NSString *location = nil;
    NSDictionary *headers = [response allHeaderFields];
    NSEnumerator *fields = [headers keyEnumerator];
    NSString *field;
    while ((field = [fields nextObject])) {
        if ([field caseInsensitiveCompare:@"Location"] == NSOrderedSame) {
            location = [headers objectForKey:field];
            break;
        }
    }
    if ([location length] && (status == 301 || status == 302 || status == 303 || status == 307 || status == 308)) {
        NSURL *target = [[NSURL URLWithString:location relativeToURL:url] absoluteURL];
        if (![[[target scheme] lowercaseString] isEqualToString:@"https"] || ![target host]) {
            [client URLProtocol:self didFailWithError:requestError(url, NSURLErrorRedirectToNonExistentLocation)];
            return;
        }
        NSNumber *redirects = [[self class] propertyForKey:@"WKHTTPSRedirectCount" inRequest:request];
        if ([redirects unsignedIntValue] >= 20) {
            [client URLProtocol:self didFailWithError:requestError(url, NSURLErrorHTTPTooManyRedirects)];
            return;
        }
        NSMutableURLRequest *next = [[request mutableCopy] autorelease];
        [next setURL:target];
        [next setValue:nil forHTTPHeaderField:@"Cookie"];
        if (!sameOrigin(url, target))
            [next setValue:nil forHTTPHeaderField:@"Authorization"];
        NSString *method = [request HTTPMethod];
        if ((status == 303 && ![method isEqualToString:@"HEAD"])
            || ((status == 301 || status == 302) && [method isEqualToString:@"POST"])) {
            [next setHTTPMethod:@"GET"];
            [next setHTTPBody:nil];
            [next setValue:nil forHTTPHeaderField:@"Content-Type"];
            [next setValue:nil forHTTPHeaderField:@"Content-Length"];
        }
        [[self class] setProperty:[NSNumber numberWithUnsignedInt:[redirects unsignedIntValue] + 1]
            forKey:@"WKHTTPSRedirectCount" inRequest:next];
        [client URLProtocol:self wasRedirectedToRequest:next redirectResponse:response];
        return;
    }
    [client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
    if (![self isStopped] && [[result objectAtIndex:1] length])
        [client URLProtocol:self didLoadData:[result objectAtIndex:1]];
    if (![self isStopped])
        [client URLProtocolDidFinishLoading:self];
}

@end
