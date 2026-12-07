cWebGLRenderingContext.syncDrawingBuffer = function () {
    var width = this.canvas.width, height = this.canvas.height, driver = this.driver;
    if (width === driver.width && height === driver.height) return;
    var pixels = width * height;
    if (pixels > 4194304) {
        this.errors.push(this.OUT_OF_MEMORY);
        return;
    }
    var color = driver._context2d.createImageData(Math.max(1, width), Math.max(1, height));
    var depth = cnvgl.malloc(pixels, 1, Float32Array), stencil = cnvgl.malloc(pixels, 1, Uint8Array);
    for (var i = 0; i < pixels; ++i) { depth[i] = 1; stencil[i] = 0; }
    driver.width = width;
    driver.height = height;
    driver.colorBuffer = color;
    driver.depthBuffer = depth;
    driver.stencilBuffer = stencil;
    driver.command('set', 'colorBuffer', color);
    driver.command('set', 'depthBuffer', depth);
    driver.command('set', 'stencilBuffer', stencil);
    var bound = this._context.drawBuffer;
    var wasDefault = bound === this._context.winDrawBuffer;
    this._context.initFramebuffer(width, height);
    if (!wasDefault) this._context.drawBuffer = bound;
};
