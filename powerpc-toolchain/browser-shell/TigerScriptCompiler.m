#import <Foundation/Foundation.h>
#include <JavaScriptCore/JavaScript.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>

static JSStringRef makeString(NSString *text)
{
    size_t length = [text length];
    unichar *characters = malloc((length ? length : 1) * sizeof(unichar));
    if (!characters)
        return NULL;
    [text getCharacters:characters];
    JSStringRef string = JSStringCreateWithCharacters(characters, length);
    free(characters);
    return string;
}

int main(int argc, char **argv)
{
    if (argc != 2)
        return 1;
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    alarm(40);
    NSData *input = [[NSFileHandle fileHandleWithStandardInput] readDataToEndOfFile];
    NSString *source = [[[NSString alloc] initWithData:input encoding:NSUTF8StringEncoding] autorelease];
    NSString *library = [NSString stringWithContentsOfFile:[NSString stringWithUTF8String:argv[1]] encoding:NSUTF8StringEncoding error:nil];
    if (!source || !library)
        return 1;
    JSGlobalContextRef context = JSGlobalContextCreate(NULL);
    JSValueRef exception = NULL;
    JSStringRef code = makeString(library);
    JSStringRef script = makeString(source);
    if (!context || !code || !script)
        return 1;
    JSEvaluateScript(context, code, NULL, NULL, 1, &exception);
    JSStringRelease(code);
    JSStringRef key = JSStringCreateWithUTF8CString("sourceText");
    if (!exception)
        JSObjectSetProperty(context, JSContextGetGlobalObject(context), key, JSValueMakeString(context, script), 0, &exception);
    JSStringRelease(script);
    JSStringRelease(key);
    JSStringRef transform = JSStringCreateWithUTF8CString("buble.transform(sourceText).code");
    JSValueRef result = exception ? NULL : JSEvaluateScript(context, transform, NULL, NULL, 1, &exception);
    JSStringRelease(transform);
    int status = 1;
    if (!exception && result && JSValueIsString(context, result)) {
        JSStringRef output = JSValueToStringCopy(context, result, NULL);
        NSString *text = [NSString stringWithCharacters:JSStringGetCharactersPtr(output) length:JSStringGetLength(output)];
        NSData *encoded = [text dataUsingEncoding:NSUTF8StringEncoding];
        if (encoded && fwrite([encoded bytes], 1, [encoded length], stdout) == [encoded length] && !fflush(stdout))
            status = 0;
        JSStringRelease(output);
    }
    JSGlobalContextRelease(context);
    [pool drain];
    return status;
}
