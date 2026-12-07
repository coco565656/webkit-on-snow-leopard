#import <Cocoa/Cocoa.h>
#import <QTKit/QTKit.h>

@interface Probe : NSObject {
    QTMovie *_movie;
    NSWindow *_window;
    NSInteger _ticks;
}
- (void)check:(NSTimer *)timer;
@end

@implementation Probe
- (void)applicationDidFinishLaunching:(NSNotification *)notification
{
    NSArray *args = [[NSProcessInfo processInfo] arguments];
    NSString *path = [args objectAtIndex:1];
    NSURL *url = [NSURL fileURLWithPath:path];
    NSError *error = nil;
    if ([args containsObject:@"classic"])
        _movie = [[QTMovie movieWithFile:path error:&error] retain];
    else {
        NSDictionary *attributes = [NSDictionary dictionaryWithObjectsAndKeys:
            url, QTMovieURLAttribute, @YES, QTMovieOpenForPlaybackAttribute, @NO,
            QTMovieOpenAsyncOKAttribute, nil];
        _movie = [[QTMovie alloc] initWithAttributes:attributes error:&error];
    }
    NSLog(@"INIT state=%@ error=%@ video=%@ audio=%@",
        [_movie attributeForKey:QTMovieLoadStateAttribute], error,
        [_movie attributeForKey:QTMovieHasVideoAttribute], [_movie attributeForKey:QTMovieHasAudioAttribute]);
    if (!_movie)
        exit(1);
    _window = [[NSWindow alloc] initWithContentRect:NSMakeRect(150, 145, 400, 300)
        styleMask:NSTitledWindowMask | NSClosableWindowMask backing:NSBackingStoreBuffered defer:NO];
    QTMovieView *view = [[[QTMovieView alloc] initWithFrame:[[_window contentView] bounds]] autorelease];
    [view setMovie:_movie];
    [view setControllerVisible:YES];
    [_window setContentView:view];
    [_window makeKeyAndOrderFront:nil];
    [_movie setRate:1.0];
    [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(check:) userInfo:nil repeats:YES];
}
- (void)check:(NSTimer *)timer
{
    NSTimeInterval time=0;
    NSTimeInterval duration=0;
    QTGetTimeInterval([_movie currentTime], &time);
    QTGetTimeInterval([_movie duration], &duration);
    NSLog(@"time=%.3f duration=%.3f rate=%.1f state=%@ error=%@", time, duration, [_movie rate],
        [_movie attributeForKey:QTMovieLoadStateAttribute], [_movie attributeForKey:QTMovieLoadStateErrorAttribute]);
    if (time > 2.0)
        exit(0);
    if (++_ticks >= 6)
        exit(1);
    if ([_movie rate] == 0)
        [_movie setRate:1.0];
}
@end
int main(void)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSApplication *app = [NSApplication sharedApplication];
    Probe *probe = [[Probe alloc] init];
    [app setDelegate:probe];
    [app run];
    [pool drain];
    return 0;
}
