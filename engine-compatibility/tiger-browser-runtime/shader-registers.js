// Private shader storage. Using numeric arrays avoids per-access typed-array
// emulation in Tiger's JavaScriptCore. Both stages share this program's registers.
function registers(count) {
    var values = new Array(count);
    for (var i = 0; i < count; ++i) values[i] = 0;
    return values;
}
this.uniform_f32 = registers(128);
this.attribute_f32 = registers(128);
this.varying_f32 = registers(128);
this.result_f32 = registers(128);
this.temp_f32 = registers(128);
this.jstemp = registers(4);
