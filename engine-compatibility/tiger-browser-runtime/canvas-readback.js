cWebGLRenderingContext.readPixels = function (x, y, width, height, format, type, output) {
    if (format !== this.RGBA || type !== this.UNSIGNED_BYTE) {
        this.errors.push(this.INVALID_ENUM);
        return;
    }
    if (width < 0 || height < 0 || !output || output.length < 4 * width * height) {
        this.errors.push(this.INVALID_VALUE);
        return;
    }
    if (!(output instanceof Uint8Array) || this._context.drawBuffer !== this._context.winDrawBuffer) {
        this.errors.push(this.INVALID_OPERATION);
        return;
    }
    var driver = this.driver, queue = driver.queue;
    while (queue.commands.length) {
        clearTimeout(queue.timer);
        queue.process();
    }
    var pixels = driver.colorBuffer.data, target = 0;
    for (var row = 0; row < height; ++row) {
        var sourceY = driver.height - 1 - y - row;
        for (var col = 0; col < width; ++col) {
            var sourceX = x + col;
            var valid = sourceX >= 0 && sourceX < driver.width && sourceY >= 0 && sourceY < driver.height;
            var offset = (sourceY * driver.width + sourceX) * 4;
            for (var channel = 0; channel < 4; ++channel)
                output[target++] = valid ? pixels[offset + channel] : 0;
        }
    }
};
