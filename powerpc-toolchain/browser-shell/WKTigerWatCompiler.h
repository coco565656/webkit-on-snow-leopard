#import <unistd.h>
#import <stdlib.h>

@interface WKTigerWatCompiler : NSObject {
    NSTask *_task;
    NSString *_work;
    NSDate *_deadline;
}
- (BOOL)compile:(NSString *)text;
- (NSString *)result;
- (void)cancel;
@end

@implementation WKTigerWatCompiler
+ (BOOL)isSelectorExcludedFromWebScript:(SEL)sel
{
    return sel != @selector(compile:) && sel != @selector(result) && sel != @selector(cancel);
}
+ (BOOL)isKeyExcludedFromWebScript:(const char *)key { return YES; }
+ (NSString *)webScriptNameForSelector:(SEL)sel { return sel == @selector(compile:) ? @"compile" : nil; }

- (BOOL)compile:(NSString *)text
{
    if (_task || ![text isKindOfClass:[NSString class]] || [text length] > 131072)
        return NO;
    NSString *program = [[NSBundle mainBundle] pathForAuxiliaryExecutable:@"wat2wasm"];
    if (!program) return NO;
    NSString *pattern = [NSTemporaryDirectory() stringByAppendingPathComponent:@"wk-wat.XXXXXXXX"];
    char *name = strdup([pattern fileSystemRepresentation]);
    if (!name || !mkdtemp(name)) { free(name); return NO; }
    _work = [[[NSFileManager defaultManager] stringWithFileSystemRepresentation:name length:strlen(name)] copy];
    free(name);
    NSString *input = [_work stringByAppendingPathComponent:@"input.wat"];
    NSString *errors = [_work stringByAppendingPathComponent:@"errors"];
    if (![[text dataUsingEncoding:NSUTF8StringEncoding] writeToFile:input atomically:YES] ||
        ![[NSFileManager defaultManager] createFileAtPath:errors contents:nil attributes:nil]) {
        [self cancel]; return NO;
    }
    NSFileHandle *errorFile = [NSFileHandle fileHandleForWritingAtPath:errors];
    _task = [[NSTask alloc] init];
    [_task setLaunchPath:program];
    [_task setCurrentDirectoryPath:_work];
    [_task setArguments:[NSArray arrayWithObjects:@"input.wat", @"-o", @"output.wasm", nil]];
    [_task setStandardError:errorFile];
    [_task setStandardOutput:[NSFileHandle fileHandleWithNullDevice]];
    @try { [_task launch]; }
    @catch (NSException *error) { [self cancel]; return NO; }
    _deadline = [[NSDate dateWithTimeIntervalSinceNow:25] retain];
    return YES;
}
- (NSString *)result
{
    if (!_task) return @"error\nNo conversion in progress.";
    if ([_task isRunning]) {
        if ([_deadline timeIntervalSinceNow] >= 0) return nil;
        [self cancel]; return @"error\nConversion timed out.";
    }
    NSString *answer = nil;
    if (![_task terminationStatus]) {
        NSData *data = [NSData dataWithContentsOfFile:[_work stringByAppendingPathComponent:@"output.wasm"]];
        if ([data length] >= 8 && [data length] <= 2097152) {
            static const char digits[] = "0123456789abcdef";
            NSMutableData *encoded = [NSMutableData dataWithLength:2 * [data length]];
            char *dst = [encoded mutableBytes];
            const unsigned char *src = [data bytes];
            unsigned int i;
            for (i = 0; i < [data length]; ++i) { dst[2*i] = digits[src[i] >> 4]; dst[2*i+1] = digits[src[i] & 15]; }
            NSString *hex = [[[NSString alloc] initWithData:encoded encoding:NSASCIIStringEncoding] autorelease];
            answer = [@"ok\n" stringByAppendingString:hex];
        }
    }
    if (!answer) {
        NSFileHandle *file = [NSFileHandle fileHandleForReadingAtPath:[_work stringByAppendingPathComponent:@"errors"]];
        NSString *message = [[[NSString alloc] initWithData:[file readDataOfLength:8192] encoding:NSUTF8StringEncoding] autorelease];
        answer = [@"error\n" stringByAppendingString:[message length] ? message : @"Could not convert this module."];
    }
    [self cancel]; return answer;
}
- (void)cancel
{
    if ([_task isRunning]) [_task terminate];
    [_task release]; _task = nil;
    [_deadline release]; _deadline = nil;
    if (_work) [[NSFileManager defaultManager] removeFileAtPath:_work handler:nil];
    [_work release]; _work = nil;
}
- (void)dealloc { [self cancel]; [super dealloc]; }
@end
