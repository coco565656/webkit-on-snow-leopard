cWebGLRenderingContext.getExtension = function () {
    return null;
};

cWebGLRenderingContext.getSupportedExtensions = function () {
    return [];
};

cWebGLRenderingContext.getParameter = function (name) {
    switch (name) {
    case this.VERSION: return 'WebGL 1.0 (cWebGL)';
    case this.SHADING_LANGUAGE_VERSION: return 'WebGL GLSL ES 1.0 (cWebGL)';
    case this.VENDOR: return 'cWebGL';
    case this.RENDERER: return 'cnvGL software rasterizer';
    case this.MAX_TEXTURE_SIZE: return 1024;
    case this.MAX_CUBE_MAP_TEXTURE_SIZE: return 0;
    case this.MAX_VERTEX_ATTRIBS: return GPU.shader.MAX_VERTEX_ATTRIBS;
    case this.MAX_VARYING_VECTORS: return GPU.shader.MAX_VARYING_VECTORS;
    case this.MAX_FRAGMENT_UNIFORM_VECTORS: return GPU.shader.MAX_FRAGMENT_UNIFORM_COMPONENTS / 4;
    case this.MAX_TEXTURE_IMAGE_UNITS:
    case this.MAX_COMBINED_TEXTURE_IMAGE_UNITS: return GPU.texture.MAX_COMBINED_TEXTURE_IMAGE_UNITS;
    case this.MAX_VERTEX_TEXTURE_IMAGE_UNITS: return 0;
    default:
        return null;
    }
};

cWebGLRenderingContext.getProgramInfoLog = function (program) {
    if (!program || !program.object)
        return null;
    var linked = this._context.shared.shaderObjects[program.object()];
    if (!linked || !(linked instanceof cnvgl.program)) {
        this.errors.push(this.INVALID_OPERATION);
        return null;
    }
    return linked.information_log || '';
};

cWebGLRenderingContext.uniform4f = function (location, x, y, z, w) {
    if (this.isLocationError(location))
        return;
    cnvgl.setContext(this._context);
    cnvgl.uniform4f(location.location(), x, y, z, w);
};
