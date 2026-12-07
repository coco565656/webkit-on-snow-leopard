const fs = require('fs');
const browserify = require('browserify');
const { Transform } = require('stream');

const bundle = browserify(require.resolve(process.argv[2]));
bundle.transform(function (file) {
    const patchImports = file === require.resolve('webassemblyjs/lib/interpreter/kernel/exec');
    if (!patchImports)
        return new Transform({ transform(chunk, encoding, next) { next(null, chunk); } });
    let source = '';
    return new Transform({
        transform(chunk, encoding, next) { source += chunk; next(); },
        flush(next) {
            if (patchImports) {
                // The interpreter calls imports with an array of boxed interpreter values.
                // JavaScript imports receive positional numbers in declaration order.
                const argumentsCall = 'var args = popArrayOfValTypes(frame, argTypes);';
                const begin = source.indexOf('var _res = subroutine.code(args.map(');
                const end = source.indexOf('break;', begin);
                if (begin === -1 || end === -1 || !source.includes(argumentsCall))
                    return next(new Error('Unexpected interpreter import call'));
                source = (source.slice(0, begin) + `
                    var values = args.map(function (arg) {
                        if (arg.type === 'i64') throw new TypeError('i64 imports require BigInt');
                        return arg.value.toNumber();
                    });
                    var _res = subroutine.code.apply(undefined, values);
                    if (resultType.length)
                        pushResult(frame, castIntoStackLocalOfType(resultType[0], _res));
                ` + source.slice(end)).replace(argumentsCall,
                    'var args = popArrayOfValTypes(frame, argTypes.slice().reverse()).reverse();');
                this.push(source);
                return next();
            }
        }
    });
}, { global: true });

function patchFetchTransport(source) {
    const opened = 'xhr.open(request.method, fixUrl(request.url), true);';
    const received = "var body = 'response' in xhr ? xhr.response : xhr.responseText;";
    if (!source.includes(opened) || !source.includes(received))
        throw new Error('Unexpected fetch transport');
    source = source.replace(opened, opened + `
        var binaryText = !('responseType' in xhr) && !!xhr.overrideMimeType;
        if (binaryText) xhr.overrideMimeType('text/plain; charset=x-user-defined');
    `).replace(received, received + `
        if (binaryText && typeof body === 'string') {
            var bytes = new Uint8Array(body.length);
            for (var i = 0; i < body.length; ++i) bytes[i] = body.charCodeAt(i) & 255;
            body = bytes.buffer;
        }
    `).replace(/function readArrayBufferAsText\(buf\) \{[\s\S]*?return chars.join\(''\)\s*\}/,
        "function readArrayBufferAsText(buf) { return new TextDecoder('utf-8').decode(new Uint8Array(buf)); }");
    return source;
}

bundle.bundle((err, data) => {
    if (err) throw err;
    fs.writeFileSync(process.argv[3], process.argv[2].endsWith('platform.js') ? patchFetchTransport(data.toString()) : data);
});
