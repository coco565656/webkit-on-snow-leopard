#import "WKMediaWindow.h"
#import <QTKit/QTKit.h>
#include <pthread.h>
#include <sys/stat.h>
#include <unistd.h>

static NSString *queryParameter(NSURL *url, NSString *name)
{
    NSEnumerator *pairs = [[[url query] componentsSeparatedByString:@"&"] objectEnumerator];
    NSString *pair;
    while ((pair = [pairs nextObject])) {
        NSRange separator = [pair rangeOfString:@"="];
        if (separator.location != NSNotFound && [[pair substringToIndex:separator.location] isEqualToString:name])
            return [[pair substringFromIndex:NSMaxRange(separator)] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    }
    return nil;
}

static NSString *videoPath(NSURL *page)
{
    NSString *host = [[page host] lowercaseString];
    NSArray *youtubeHosts = [NSArray arrayWithObjects:@"www.youtube.com", @"youtube.com", @"m.youtube.com", nil];
    NSArray *nicoHosts = [NSArray arrayWithObjects:@"www.nicovideo.jp", @"nicovideo.jp", @"sp.nicovideo.jp", nil];
    NSString *videoID = nil;
    NSString *provider = nil;
    if ([youtubeHosts containsObject:host] && [[page path] isEqualToString:@"/watch"]) {
        provider = @"youtube";
        videoID = queryParameter(page, @"v");
    } else if ([host isEqualToString:@"youtu.be"] || ([youtubeHosts containsObject:host] && [[page path] hasPrefix:@"/shorts/"])) {
        provider = @"youtube";
        videoID = [[page path] lastPathComponent];
    } else if ([host isEqualToString:@"nico.ms"] || ([nicoHosts containsObject:host] && [[page path] hasPrefix:@"/watch/"])) {
        provider = @"nico";
        videoID = [[page path] lastPathComponent];
    }
    if ([provider isEqualToString:@"youtube"] && [videoID length] == 11) {
        NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
            @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"];
        if ([videoID rangeOfCharacterFromSet:[allowed invertedSet]].location == NSNotFound)
            return [@"youtube/" stringByAppendingString:videoID];
    }
    if ([provider isEqualToString:@"nico"] && [videoID length] > 2 && [videoID length] <= 14) {
        NSString *prefix = [videoID substringToIndex:2];
        NSCharacterSet *digits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
        if (([prefix isEqualToString:@"sm"] || [prefix isEqualToString:@"nm"] || [prefix isEqualToString:@"so"])
            && [[videoID substringFromIndex:2] rangeOfCharacterFromSet:[digits invertedSet]].location == NSNotFound)
            return [@"nico/" stringByAppendingString:videoID];
    }
    return nil;
}

@implementation WKMediaWindow

- (void)show
{
    if (!_window) {
        _window = [[NSWindow alloc] initWithContentRect:NSMakeRect(155, 145, 720, 460)
            styleMask:NSTitledWindowMask | NSClosableWindowMask | NSResizableWindowMask
            backing:NSBackingStoreBuffered defer:NO];
        [_window setTitle:@"WKBrowser Video"];
        [_window setReleasedWhenClosed:NO];
        [_window setDelegate:self];
        _view = [[QTMovieView alloc] initWithFrame:NSMakeRect(0, 25, 720, 435)];
        [_view setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
        [_view setControllerVisible:YES];
        [[_window contentView] addSubview:_view];
        _status = [[NSTextField alloc] initWithFrame:NSMakeRect(8, 4, 704, 18)];
        [_status setEditable:NO];
        [_status setBordered:NO];
        [_status setDrawsBackground:NO];
        [_status setAutoresizingMask:NSViewWidthSizable];
        [[_window contentView] addSubview:_status];
    }
    [_window makeKeyAndOrderFront:nil];
}

- (void)setMessage:(NSString *)message
{
    [_status setStringValue:message];
    if (_diagnostics)
        NSLog(@"MEDIA %@", message);
}

- (void)stop
{
    [_probe invalidate];
    _probe = nil;
    NSTask *preparation = _preparation;
    _preparation = nil;
    if (preparation) {
        [[NSNotificationCenter defaultCenter] removeObserver:self
            name:NSTaskDidTerminateNotification object:preparation];
        if ([preparation isRunning])
            [preparation terminate];
        [preparation release];
    }
    [_movie stop];
    [_view setMovie:nil];
    [_movie release];
    _movie = nil;
    if (_directory) {
        NSFileManager *files = [NSFileManager defaultManager];
#if __MAC_OS_X_VERSION_MIN_REQUIRED < 1050
        [files removeFileAtPath:_directory handler:nil];
#else
        [files removeItemAtPath:_directory error:NULL];
#endif
        [_directory release];
        _directory = nil;
    }
}

- (void)close
{
    [self stop];
    [_window close];
}

- (void)windowWillClose:(NSNotification *)notification
{
    [self stop];
}

- (void)inspectMovie:(NSTimer *)timer
{
    NSTimeInterval seconds = 0;
    if (QTGetTimeInterval([_movie currentTime], &seconds))
        NSLog(@"MEDIA TIME %.3f RATE %.2f", seconds, [_movie rate]);
}

- (void)openMovie:(NSURL *)file
{
    NSError *error = nil;
    NSDictionary *attributes = [NSDictionary dictionaryWithObjectsAndKeys:
        file, QTMovieURLAttribute,
#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
        [NSNumber numberWithBool:YES], QTMovieOpenForPlaybackAttribute,
#endif
        [NSNumber numberWithBool:NO], QTMovieOpenAsyncOKAttribute, nil];
    _movie = [[QTMovie alloc] initWithAttributes:attributes error:&error];
    if (!_movie) {
        [self setMessage:[error localizedDescription] ?: @"Unable to open this movie."];
        return;
    }
    [_view setMovie:_movie];
    [_movie setRate:1.0];
    [self setMessage:@"Playing"];
    if (_diagnostics) {
        NSTimeInterval duration = 0;
        QTGetTimeInterval([_movie duration], &duration);
        NSLog(@"MEDIA STREAM duration=%.3f video=%@ audio=%@", duration,
            [_movie attributeForKey:QTMovieHasVideoAttribute], [_movie attributeForKey:QTMovieHasAudioAttribute]);
    }
    if (_diagnostics)
        _probe = [NSTimer scheduledTimerWithTimeInterval:1 target:self
            selector:@selector(inspectMovie:) userInfo:nil repeats:YES];
}

- (void)playFile:(NSURL *)file diagnostics:(BOOL)diagnostics
{
    [self stop];
    _diagnostics = diagnostics;
    [self show];
    [self openMovie:file];
}

- (void)playPage:(NSURL *)page diagnostics:(BOOL)diagnostics
{
    [self stop];
    _diagnostics = diagnostics;
    [self show];
    NSString *path = videoPath(page);
    if (!path) {
        [self setMessage:@"Open a YouTube or NicoNico video page first."];
        return;
    }
    NSString *resources = [[NSBundle mainBundle] resourcePath];
    NSString *tools = [resources stringByAppendingPathComponent:@"StandaloneMedia"];
    NSString *runtime = [tools stringByAppendingPathComponent:@"runtime"];
    NSString *python = [runtime stringByAppendingPathComponent:@"bin/python3"];
    NSFileManager *files = [NSFileManager defaultManager];
    if (![files isExecutableFileAtPath:python]) {
        [self setMessage:@"This build is missing its video runtime."];
        return;
    }
    NSString *pattern = [NSTemporaryDirectory() stringByAppendingPathComponent:@"wkvideo.XXXXXX"];
    char *buffer = strdup([pattern fileSystemRepresentation]);
    char *directory = NULL;
#if __MAC_OS_X_VERSION_MIN_REQUIRED < 1050
    int descriptor = buffer ? mkstemp(buffer) : -1;
    if (descriptor >= 0) {
        close(descriptor);
        if (!unlink(buffer) && !mkdir(buffer, 0700))
            directory = buffer;
    }
#else
    if (buffer)
        directory = mkdtemp(buffer);
#endif
    if (directory)
        _directory = [[[NSFileManager defaultManager] stringWithFileSystemRepresentation:directory
            length:strlen(directory)] copy];
    free(buffer);
    if (!_directory) {
        [self setMessage:@"Unable to create a temporary movie file."];
        return;
    }
    NSString *logPath = [_directory stringByAppendingPathComponent:@"preparation.log"];
    [files createFileAtPath:logPath contents:nil attributes:nil];
    NSFileHandle *log = [NSFileHandle fileHandleForWritingAtPath:logPath];
    if (!log) {
        [self stop];
        [self setMessage:@"Unable to create a video log."];
        return;
    }
    NSArray *video = [path componentsSeparatedByString:@"/"];
    _preparation = [[NSTask alloc] init];
    [_preparation setLaunchPath:python];
    [_preparation setArguments:[NSArray arrayWithObjects:@"-I", @"-B",
        [tools stringByAppendingPathComponent:@"media-local.py"], tools,
        [video objectAtIndex:0], [video objectAtIndex:1],
        [_directory stringByAppendingPathComponent:@"movie.mp4"], nil]];
    NSMutableDictionary *environment = [NSMutableDictionary dictionaryWithDictionary:[[NSProcessInfo processInfo] environment]];
    [environment setObject:[resources stringByAppendingPathComponent:@"cacert.pem"] forKey:@"SSL_CERT_FILE"];
    [_preparation setEnvironment:environment];
    [_preparation setStandardOutput:log];
    [_preparation setStandardError:log];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(preparationFinished:)
        name:NSTaskDidTerminateNotification object:_preparation];
    [self setMessage:@"Preparing video..."];
    @try {
        [_preparation launch];
    } @catch (NSException *exception) {
        [[NSNotificationCenter defaultCenter] removeObserver:self
            name:NSTaskDidTerminateNotification object:_preparation];
        [_preparation release];
        _preparation = nil;
        [self stop];
        [self setMessage:_diagnostics ? [exception reason] : @"Unable to start the video runtime."];
    }
}

- (void)preparationFinished:(NSNotification *)notification
{
    if (!pthread_main_np()) {
        [self performSelectorOnMainThread:_cmd withObject:notification waitUntilDone:NO];
        return;
    }
    NSTask *task = [notification object];
    if (task != _preparation)
        return;
    [[NSNotificationCenter defaultCenter] removeObserver:self name:NSTaskDidTerminateNotification object:task];
    int status = [task terminationStatus];
    [_preparation release];
    _preparation = nil;
    if (!status) {
        [self openMovie:[NSURL fileURLWithPath:[_directory stringByAppendingPathComponent:@"movie.mp4"]]];
        return;
    }
    if (_diagnostics) {
        NSString *logPath = [_directory stringByAppendingPathComponent:@"preparation.log"];
        NSLog(@"MEDIA PREPARATION %@", [NSString stringWithContentsOfFile:logPath encoding:NSUTF8StringEncoding error:NULL]);
    }
    [self stop];
    [self setMessage:@"This video could not be prepared for playback."];
}

@end
