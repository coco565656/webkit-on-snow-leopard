#import <Cocoa/Cocoa.h>
#import <OpenGL/gl.h>

static void inspect(const char *label, const NSOpenGLPixelFormatAttribute *attributes)
{
    NSOpenGLPixelFormat *format = [[NSOpenGLPixelFormat alloc] initWithAttributes:attributes];
    NSOpenGLContext *context = format ? [[NSOpenGLContext alloc] initWithFormat:format shareContext:nil] : nil;
    if (!context) {
        printf("%s: context unavailable\n", label);
    } else {
        [context makeCurrentContext];
        const GLubyte *version = glGetString(GL_VERSION);
        const GLubyte *renderer = glGetString(GL_RENDERER);
        const GLubyte *shaders = glGetString(GL_SHADING_LANGUAGE_VERSION);
        printf("%s: %s | %s | GLSL %s\n", label, version ? (const char *)version : "?",
            renderer ? (const char *)renderer : "?", shaders ? (const char *)shaders : "?");
        [NSOpenGLContext clearCurrentContext];
        [context release];
    }
    [format release];
}

int main(void)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    const NSOpenGLPixelFormatAttribute legacy[] = { NSOpenGLPFAAccelerated, 0 };
    // Profile selectors were added after the SDKs tested by this probe.
    const NSOpenGLPixelFormatAttribute core32[] = { 99, 0x3200, 0 };
    inspect("Accelerated legacy", legacy);
    inspect("OpenGL 3.2 core", core32);
    [pool release];
    return 0;
}
