"""Assemble the canvas software renderer from the pinned upstream cwebgl checkout."""
from pathlib import Path
import re
import subprocess
import sys

src = Path(sys.argv[1])
revision = subprocess.check_output(['git', '-C', str(src), 'rev-parse', 'HEAD'], text=True).strip()
assert revision == '0b10350a48eed651990af29a2727035dbb486f56'

def resource(name):
    text = (src / name).read_text(encoding='cp1252')
    if name == 'WebGL/WebGLRenderingContext.js':
        text = re.sub(r'(if \(location == -1\)\s*\{\s*)return 0;', r'\g<1>return null;', text)
        text = text.replace('//todo: check origin-clean flag', Path('texture-size-check.js').read_text())
        text = text.replace('t = new Uint8Array(width * height * 4);', 't = new Array(width * height * 4);')
        for method in ('viewport', 'drawArrays', 'drawElements', 'clear'):
            text = re.sub(r'(cWebGLRenderingContext\.' + method + r' = function\([^)]*\) \{)', r'\g<1>\n        this.syncDrawingBuffer();', text)
        start = text.index('cWebGLRenderingContext.getParameter =')
        end = text.index('};', start) + 2
        text = text[:start] + Path('webgl-capabilities.js').read_text() + Path('resize-gl-buffer.js').read_text() + text[end:]
        pos = text.index('cWebGLRenderingContext.getError =')
        text = text[:pos] + Path('canvas-readback.js').read_text() + '\n' + text[pos:]
    if name == 'cWebGL.js':
        text = text.replace('_.contexts[this]', 'this.__wkCanvasGLContext')
    if name == 'drivers/cnvGL/cnvGL.js':
        text = text.replace('state = glsl.compile(source, options);', Path('preprocess-shader.js').read_text())
        text = text.replace('code = shaders[i].out.getIR();', "if (!shaders[i].out) { this.linkStatus = false; this.linkLog = 'Attached shader did not compile'; return; }\n            code = shaders[i].out.getIR();")
        text = text.replace('window.setTimeout(el, 1000 / 60)', 'window.setTimeout(function () { func(Date.now()); }, 1000 / 60)')
        text = text.replace('mask && cnvgl.', 'mask & cnvgl.')
    if name == 'external/glsl2js/glsl.js':
        start = text.index('this.heap = new ArrayBuffer(640 * 4);')
        end = text.index('}', start)
        text = text[:start] + Path('shader-registers.js').read_text() + text[end:]
        text = re.sub(r'(uniform_f32|attribute_f32|varying_f32|result_f32|temp_f32|jstemp)(\s*= )new stdlib.Float32Array\(heap,[^)]*\)', r'\1\2heap.\1', text)
        text = text.replace('this.library, this.context.heap', 'this.library, this.context')
        start = text.index('proto.mergeSymbols = function(object)')
        end = text.index('proto.findSymbolCollision =', start)
        text = text[:start] + Path('link-shader-symbols.js').read_text() + '\n' + text[end:]
        text = text.replace('this.mergeSymbols(object);', 'var restore = this.mergeSymbols(object); try {')
        text = text.replace('this.fragment_code = this.current;', 'this.fragment_code = this.current;', 1)
        start = text.index('proto.addObjectCode =')
        end = text.index('return true;', start)
        text = text[:end] + ' } finally { restore(); }\n        ' + text[end:]
        text = text.replace("//case '+=':",  Path('compound-shader-assignment.js').read_text(), 1)
    if name == 'cnvGL/functions/uniforms.js':
        text = text.replace('v0, v1, v2, v4)', 'v0, v1, v2, v3)')
    if name == 'cnvGL/functions/shaderapi.js':
        text = text.replace('ctx.driver.linkErrors', 'ctx.driver.linkLog')
    if name == 'cnvGL/functions/enable.js':
        text = text.replace('case cnvgl.DEPTH_TEST:', 'case cnvgl.POLYGON_OFFSET_FILL: ctx.polygon.offsetFill = s; break;\n            case cnvgl.DEPTH_TEST:')
    if name == 'drivers/cnvGL/cnvGL.js':
        text = text.replace('case cnvgl.DEPTH_TEST:', "case cnvgl.POLYGON_OFFSET_FILL: this.command('set', 'polygonOffsetFill', v); break;\n            case cnvgl.DEPTH_TEST:", 1)
    if name == 'cnvGL/functions/draw.js':
        key = 'array_obj = array_objs[attrib_obj.location];'
        text = text.replace(key, key + '''
            if (!array_obj.enabled) {
                ctx.driver.command('constantAttribute', attrib_obj.location, array_obj.value || [0, 0, 0, 1]);
                continue;
            }
            if (!array_obj.buffer_obj) {
                cnvgl.throw_error(cnvgl.INVALID_OPERATION, ctx);
                return false;
            }''')
        text = text.replace('uploadAttributes(ctx);', 'if (uploadAttributes(ctx) === false) return;')
    if name == 'external/jsgpu/gpu.js':
        text = text.replace('this.getPolygonFaceDir(prim)', 'this.getPolygonFaceDir(state, prim)')
        text = re.sub(r'new Float32Array\((GPU.memory.(?:result|varying)|v1.(?:varying|result)|this.v1.(?:varying|result))\)', r'\1.slice()', text)
        text = text.replace('this.color = new Float32Array(4)', 'this.color = [0, 0, 0, 0]')
        text = text.replace('mask && cnvgl.', 'mask & cnvgl.')
        start = text.index('c_buffer[i    ] = c_mask')
        end = text.index('};', start)
        text = text[:start] + '''for (var channel = 0; channel < 4; ++channel) {
            if (c_mask[channel])
                c_buffer[i + channel] = Math.max(0, Math.min(255, Math.round(c[channel])));
        }
        ''' + text[end:]
        text = text.replace('state.viewportW * (yi - .5)', 'state.colorBuffer.width * (yi - .5)')
        key = 'GPU.commands.uploadAttributes ='
        text = text.replace(key, '''GPU.commands.constantAttribute = function(ctx, cmd, location, value) {
            GPU.memory.attributes_src[location] = { start:location * 4, size:4, constant:true, data:value };
            return true;
        };
        ''' + key)
        text = text.replace('attr.data[n * 4 + j]', 'attr.data[(attr.constant ? 0 : n * 4) + j]')

        point = 'v3 = this.v3 = prim.vertices[2];'
        text = text.replace(point, point + '\n' + Path('polygon-depth-offset.js').read_text())
        point = 'int.interpolateTriangle(this.v1.zw, this.v2.zw, this.v3.zw)'
        text = text.replace(point, 'Math.max(0, Math.min(1, ' + point + ' + this.depthOffset))')
    return re.sub(r"(?m)^\s*include\('([^']+)'\);", lambda match: '\n' + resource(match[1]), text)

parts = re.findall(r"(?m)^\$include\('([^']+)'\);", (src / 'cWebGL.php').read_text())
# Typed array constructors are shared with the Wasm runtime installed by the shell.
parts.remove('library/TypedArray/TypedArray.js')
Path('TigerWebGL.js').write_text('\n'.join(resource(name) for name in parts))
subprocess.run(['node', 'wasm/format-webgl.js', 'TigerWebGL.js'], check=True)

preprocessor = Path('TigerShaderPreprocessor.js').read_text()
renderer = Path('TigerWebGL.js')
renderer.write_text(preprocessor + '\n' + renderer.read_text())
