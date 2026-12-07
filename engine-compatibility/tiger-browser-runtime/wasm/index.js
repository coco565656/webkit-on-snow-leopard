if (!window.WebAssembly) {
    var api = require('webassemblyjs');
    var compiler = require('webassemblyjs/lib/compiler/compile/module');
    var decode = require('@webassemblyjs/wasm-parser').decode;
    function Module(bytes) {
        if (!(this instanceof Module)) throw new TypeError('Module requires new');
        return compiler.createCompiledModule(decode(bytes));
    }
    Module.prototype = compiler.Module.prototype;
    api.Module = Module;
    var NativeInstance = api.Instance;
    function Instance(module, imports) {
        if (!(this instanceof Instance)) throw new TypeError("Instance requires new");
        return new NativeInstance(module, imports === undefined ? {} : imports);
    }
    Instance.prototype = NativeInstance.prototype;
    api.Instance = Instance;
    var instantiateBytes = api.instantiate;
    api.instantiate = function (input, imports) {
        if (input instanceof Module)
            return Promise.resolve().then(function () { return new api.Instance(input, imports || {}); });
        return instantiateBytes(input, imports);
    };
    function readModule(response) {
        if (!response.ok) throw new TypeError('HTTP ' + response.status);
        if ((response.headers.get('Content-Type') || '').split(';')[0].trim().toLowerCase() !== 'application/wasm')
            throw new TypeError('Expected application/wasm');
        return response.arrayBuffer();
    }
    api.instantiateStreaming = function (source, imports) {
        return Promise.resolve(source).then(readModule).then(function (bytes) { return api.instantiate(bytes, imports); });
    };
    api.compileStreaming = function (source) {
        return Promise.resolve(source).then(readModule).then(api.compile);
    };
    window.WebAssembly = api;
}
