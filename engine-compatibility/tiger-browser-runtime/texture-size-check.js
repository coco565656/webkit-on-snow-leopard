var uploadWidth = arguments.length === 9 ? format : source && (source.naturalWidth || source.width);
var uploadHeight = arguments.length === 9 ? type : source && (source.naturalHeight || source.height);
var maximum = this.getParameter(this.MAX_TEXTURE_SIZE);
if (level < 0 || level > 10 || uploadWidth < 0 || uploadHeight < 0 ||
    uploadWidth > (maximum >> level) || uploadHeight > (maximum >> level)) {
    this.errors.push(this.INVALID_VALUE);
    return;
}
