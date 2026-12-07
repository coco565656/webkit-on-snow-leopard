#import <Cocoa/Cocoa.h>

@class QTMovie;
@class QTMovieView;

#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
@interface WKMediaWindow : NSObject <NSWindowDelegate> {
#else
@interface WKMediaWindow : NSObject {
#endif
    NSWindow *_window;
    QTMovieView *_view;
    NSTextField *_status;
    NSTask *_preparation;
    NSTimer *_preparationProbe;
    NSString *_directory;
    QTMovie *_movie;
    NSTimer *_probe;
    BOOL _diagnostics;
}
- (void)close;
- (void)playPage:(NSURL *)page diagnostics:(BOOL)diagnostics;
- (void)playFile:(NSURL *)file diagnostics:(BOOL)diagnostics;
@end
