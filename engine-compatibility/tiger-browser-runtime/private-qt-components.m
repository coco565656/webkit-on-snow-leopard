#import <Foundation/Foundation.h>
#include <Carbon/Carbon.h>

BOOL WKRegisterPrivateMovieComponents(NSString *directory)
{
    NSArray *components = [[NSFileManager defaultManager] directoryContentsAtPath:directory];
    if (![components count]) return NO;
    NSEnumerator *iterator = [components objectEnumerator];
    NSString *name;
    while ((name = [iterator nextObject])) {
        if (![[name pathExtension] isEqualToString:@"component"]) continue;
        NSString *path = [directory stringByAppendingPathComponent:name];
        FSRef ref;
        OSStatus status = FSPathMakeRef((const UInt8 *)[path fileSystemRepresentation], &ref, NULL);
        if (!status) status = RegisterComponentFileRef(&ref, 0);
        if (status) {
            NSLog(@"Could not register process-local component %@ (%ld)", name, (long)status);
            return NO;
        }
    }
    return YES;
}
