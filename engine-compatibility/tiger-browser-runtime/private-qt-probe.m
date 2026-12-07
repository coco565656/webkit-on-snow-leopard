#import <Cocoa/Cocoa.h>
#import <QTKit/QTKit.h>
#include <QuickTime/QuickTime.h>
#include <dlfcn.h>
extern BOOL WKRegisterPrivateMovieComponents(NSString *directory);
int main(int argc, char **argv)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    if (argc < 2) return 1;
    if (argc == 3 && !WKRegisterPrivateMovieComponents([NSString stringWithUTF8String:argv[2]])) return 4;
    [NSApplication sharedApplication];
    NSError *error = nil;
    QTMovie *movie = [QTMovie movieWithFile:[NSString stringWithUTF8String:argv[1]] error:&error];
    Dl_info info;
    dladdr(EnterMovies, &info);
    NSLog(@"QuickTime %s, QTKit %@, movie %@, error %@", info.dli_fname,
          [[NSBundle bundleForClass:[QTMovie class]] bundlePath], movie, error);
    if (!movie) return 2;
    [movie play];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.9]];
    [movie stop];
    NSImage *frame = [movie currentFrameImage];
    NSData *data = [frame TIFFRepresentation];
    NSLog(@"movie time %lld/%ld, dimensions %@, decoded %u TIFF bytes", [movie currentTime].timeValue,
          [movie currentTime].timeScale, NSStringFromSize([frame size]), (unsigned)[data length]);
    if ([data length]) [data writeToFile:@"private-qt-frame.tiff" atomically:YES];
    [pool release];
    return data ? 0 : 3;
}
