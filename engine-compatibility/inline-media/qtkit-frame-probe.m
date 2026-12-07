#import <AppKit/AppKit.h>
#import <QTKit/QTKit.h>

static void inspect(CGImageRef frame, NSString* label, NSError* error)
{
    if (!frame) {
        NSLog(@"%@ has no frame: %@", label, error);
        return;
    }
    unsigned char pixels[8 * 8 * 4] = { 0 };
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef bitmap = CGBitmapContextCreate(pixels, 8, 8, 8, 32, space, kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    CGContextDrawImage(bitmap, CGRectMake(0, 0, 8, 8), frame);
    CGContextRelease(bitmap);
    unsigned minimum = 255, maximum = 0, filled = 0;
    for (unsigned index = 0; index < sizeof(pixels); index += 4) {
        if (pixels[index] < minimum)
            minimum = pixels[index];
        if (pixels[index] > maximum)
            maximum = pixels[index];
        filled += pixels[index + 3] > 0;
    }
    NSLog(@"%@ %zux%zu red=%u..%u nontransparent=%u", label,
        CGImageGetWidth(frame), CGImageGetHeight(frame), minimum, maximum, filled);
}

int main(int argc, char** argv)
{
    if (argc < 2)
        return 1;
    NSAutoreleasePool* pool = [[NSAutoreleasePool alloc] init];
    NSURL* url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]];
    for (NSNumber* playback in [NSArray arrayWithObjects:[NSNumber numberWithBool:YES], [NSNumber numberWithBool:NO], nil]) {
        NSError* error = nil;
        NSDictionary* attributes = [NSDictionary dictionaryWithObjectsAndKeys:url, QTMovieURLAttribute, playback, QTMovieOpenForPlaybackAttribute, [NSNumber numberWithBool:NO], QTMovieOpenAsyncOKAttribute, nil];
        QTMovie* movie = [[QTMovie alloc] initWithAttributes:attributes error:&error];
        NSLog(@"Playback mode %@, movie %@, video %@, error %@", playback, movie,
            [movie attributeForKey:QTMovieHasVideoAttribute], error);
        if (!movie)
            continue;
        QTTime timestamp = QTMakeTimeWithTimeInterval(1.4);
        NSDictionary* cg = [NSDictionary dictionaryWithObjectsAndKeys:QTMovieFrameImageTypeCGImageRef, QTMovieFrameImageType, nil];
        CGImageRef frame = [movie frameImageAtTime:timestamp withAttributes:cg error:&error];
        inspect(frame, @"CGImage", error);
        NSImage* image = [movie frameImageAtTime:timestamp];
        inspect([image CGImageForProposedRect:NULL context:nil hints:nil], @"NSImage", nil);
        [movie release];
    }
    [pool drain];
    return 0;
}
