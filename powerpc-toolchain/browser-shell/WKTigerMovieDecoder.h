// Converts MP4 video bytes fetched by this document to a Tiger QuickTime codec.
#import <unistd.h>
#import <stdlib.h>

@interface WKTigerMovieDecoder : NSObject {
    NSTask *_task;
    NSString *_directory;
}
- (id)initWithMovieBytes:(NSString *)bytes;
- (NSString *)result;
- (void)cancel;
@end

@implementation WKTigerMovieDecoder
+ (BOOL)isSelectorExcludedFromWebScript:(SEL)selector
{
    return selector != @selector(result) && selector != @selector(cancel);
}
+ (BOOL)isKeyExcludedFromWebScript:(const char *)key { return YES; }
- (id)initWithMovieBytes:(NSString *)bytes
{
    if (!(self = [super init])) return nil;
    if (![bytes isKindOfClass:[NSString class]] || ![bytes length] || [bytes length] > 64U*1024*1024) {
        [self release];
        return nil;
    }
    NSString *program = [[NSBundle mainBundle] pathForResource:@"ffmpeg" ofType:nil];
    NSString *pattern = [NSTemporaryDirectory() stringByAppendingPathComponent:@"wkbrowser-film.XXXXXX"];
    char *path = strdup([pattern fileSystemRepresentation]);
    if (program && path && mkdtemp(path))
        _directory = [[[NSFileManager defaultManager] stringWithFileSystemRepresentation:path length:strlen(path)] copy];
    free(path);
    NSString *input = [_directory stringByAppendingPathComponent:@"input.mp4"];
    if (!input || ![[bytes dataUsingEncoding:NSISOLatin1StringEncoding] writeToFile:input atomically:YES]) {
        [self release];
        return nil;
    }
    _task = [[NSTask alloc] init];
    [_task setLaunchPath:program];
    [_task setCurrentDirectoryPath:_directory];
    [_task setArguments:[NSArray arrayWithObjects:@"-nostdin", @"-loglevel", @"error",
        @"-protocol_whitelist", @"file", @"-f", @"mov", @"-i", @"input.mp4",
        @"-map", @"0:v:0", @"-map", @"0:a:0?", @"-vf", @"scale=min(480\\,iw):-2",
        @"-c:v", @"mpeg4", @"-q:v", @"4", @"-c:a", @"aac", @"-b:a", @"96k",
        @"-fs", @"67108864", @"output.mp4", nil]];
    @try { [_task launch]; }
    @catch (NSException *exception) { [_task release]; _task = nil; [self release]; return nil; }
    return self;
}
- (NSString *)result
{
    if (!_task) return @"";
    if ([_task isRunning]) return nil;
    NSString *bytes = nil;
    if (![_task terminationStatus]) {
        NSData *movie = [NSData dataWithContentsOfFile:[_directory stringByAppendingPathComponent:@"output.mp4"]];
        if (movie) bytes = [[[NSString alloc] initWithData:movie encoding:NSISOLatin1StringEncoding] autorelease];
    }
    [self cancel];
    return bytes ? bytes : @"";
}
- (void)cancel
{
    if ([_task isRunning]) [_task terminate];
    [_task release]; _task = nil;
    if (_directory) [[NSFileManager defaultManager] removeFileAtPath:_directory handler:nil];
    [_directory release]; _directory = nil;
}
- (void)dealloc { [self cancel]; [super dealloc]; }
@end
