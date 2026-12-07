#define GL_GLEXT_PROTOTYPES
#include <GL/osmesa.h>
#include <GL/glext.h>
#include <stdio.h>

static GLuint compileShader(GLenum kind, const char *text)
{
    GLuint shader = glCreateShader(kind);
    GLint compiled = 0;
    glShaderSource(shader, 1, &text, NULL);
    glCompileShader(shader);
    glGetShaderiv(shader, GL_COMPILE_STATUS, &compiled);
    if (compiled)
        return shader;
    char log[1024];
    glGetShaderInfoLog(shader, sizeof(log), NULL, log);
    fprintf(stderr, "%s\n", log);
    glDeleteShader(shader);
    return 0;
}

int main(void)
{
    const int options[] = {
        OSMESA_FORMAT, OSMESA_RGBA,
        OSMESA_PROFILE, OSMESA_CORE_PROFILE,
        OSMESA_CONTEXT_MAJOR_VERSION, 3,
        OSMESA_CONTEXT_MINOR_VERSION, 3,
        0
    };
    OSMesaContext context = OSMesaCreateContextAttribs(options, NULL);
    unsigned char buffer[4 * 32 * 32] = { 0 }, center[4];
    if (!context || !OSMesaMakeCurrent(context, buffer, GL_UNSIGNED_BYTE, 32, 32))
        return 1;
    printf("Renderer %s\nVersion %s\nShader language %s\n",
        glGetString(GL_RENDERER), glGetString(GL_VERSION), glGetString(GL_SHADING_LANGUAGE_VERSION));
    GLuint vertex = compileShader(GL_VERTEX_SHADER, "#version 330 core\n"
        "const vec2 p[] = vec2[3](vec2(-1,-1), vec2(3,-1), vec2(-1,3));\n"
        "void main() { gl_Position = vec4(p[gl_VertexID], 0, 1); }");
    GLuint fragment = compileShader(GL_FRAGMENT_SHADER, "#version 330 core\n"
        "out vec4 color; void main() { color = vec4(0.2, 0.4, 0.6, 1); }");
    if (!vertex || !fragment)
        return 2;
    GLuint program = glCreateProgram(), vao = 0;
    GLint linked = 0;
    glAttachShader(program, vertex);
    glAttachShader(program, fragment);
    glLinkProgram(program);
    glGetProgramiv(program, GL_LINK_STATUS, &linked);
    if (!linked)
        return 3;
    glUseProgram(program);
    glGenVertexArrays(1, &vao);
    glBindVertexArray(vao);
    glViewport(0, 0, 32, 32);
    glDrawArrays(GL_TRIANGLES, 0, 3);
    glFinish();
    glReadPixels(16, 16, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, center);
    GLenum error = glGetError();
    printf("Pixel %u %u %u %u, GL error %u\n", center[0], center[1], center[2], center[3], error);
    const unsigned char *bufferCenter = &buffer[4 * (16 * 32 + 16)];
    printf("RGBA buffer %u %u %u %u\n", bufferCenter[0], bufferCenter[1], bufferCenter[2], bufferCenter[3]);
    for (unsigned channel = 0; channel < 4; ++channel) {
        if (bufferCenter[channel] != center[channel])
            error = 1;
    }
    OSMesaDestroyContext(context);
    return error || center[0] != 51 || center[1] != 102 || center[2] != 153 || center[3] != 255;
}
