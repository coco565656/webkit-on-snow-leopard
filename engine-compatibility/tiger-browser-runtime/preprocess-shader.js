try {
    if (/^[ \t]*#/m.test(source)) {
        source = wkTigerGLSL.preprocess(source, {
            defines: { GL_ES: '1', __VERSION__: '100', GL_FRAGMENT_PRECISION_HIGH: '1' },
            preserve: { extension: function () { return true; }, version: function () { return true; } },
            stopOnError: true
        });
        source = source.replace(/^[ \t]*#version[ \t]+100[ \t]*$/m, '');
    }
    state = glsl.compile(source, options);
} catch (error) {
    this.compileStatus = false;
    this.compileLog = String(error.message || error);
    delete shader.out;
    return;
}
if (!state.status)
    delete shader.out;
