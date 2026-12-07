this.depthOffset = 0;
if (state.polygonOffsetFill) {
    var x21 = v2.xw - v1.xw, y21 = v2.yw - v1.yw, z21 = v2.zw - v1.zw;
    var x31 = v3.xw - v1.xw, y31 = v3.yw - v1.yw, z31 = v3.zw - v1.zw;
    var determinant = x21 * y31 - x31 * y21;
    if (determinant) {
        var dzdx = (z21 * y31 - z31 * y21) / determinant;
        var dzdy = (x21 * z31 - x31 * z21) / determinant;
        // Float32 depth buffer. Use the spacing at the triangle's largest depth.
        var depth = Math.max(Math.abs(v1.zw), Math.abs(v2.zw), Math.abs(v3.zw));
        var resolution = Math.pow(2, Math.max(-126, Math.floor(Math.log(depth) / Math.LN2)) - 23);
        this.depthOffset = Math.max(Math.abs(dzdx), Math.abs(dzdy)) * (state.polygonOffsetFactor || 0)
            + resolution * (state.polygonOffsetUnits || 0);
    }
}
