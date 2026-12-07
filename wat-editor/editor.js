(function (createCompiler) {
    var grid = document.getElementById('split-grid');
    if (!grid || grid.querySelector('textarea, [contenteditable=true]') || document.getElementById('wk-wat-form')) return;
    var form = document.createElement('form');
    form.id = 'wk-wat-form';
    var label = document.createElement('label');
    label.htmlFor = 'wk-wat-input';
    label.textContent = 'WebAssembly text (WABT 1.0.6 compatibility editor)';
    var input = document.createElement('textarea');
    input.id = label.htmlFor;
    input.rows = 8;
    input.style.cssText = 'display:block;width:96%;font:14px Monaco,monospace;margin:6px 0';
    input.value = '(module\n  (func (export "answer") (result i32)\n    i32.const 42))';
    var button = document.createElement('button');
    button.type = 'submit';
    button.textContent = 'Convert to WebAssembly';
    var output = document.createElement('pre');
    output.style.cssText = 'white-space:pre-wrap;word-wrap:break-word;margin:8px 0';
    output.setAttribute('role', 'status');
    var download = document.createElement(a);
    download.textContent = Save module.wasm;
    download.download = module.wasm;
    download.hidden = true;
    var binaryURL;
    function clearResult() {
        if (binaryURL) URL.revokeObjectURL(binaryURL);
        binaryURL = null;
        download.hidden = true;
        download.removeAttribute(href);
        output.textContent = ;
    }
    input.addEventListener(input, clearResult);
    var compiler;
    form.onsubmit = function (event) {
        event.preventDefault();
        clearResult();
        var module;
        try {
            if (input.value.length > 262144) throw Error('Maximum input is 256 Ki characters.');
            if (!compiler) compiler = createCompiler();
            module = compiler.parseWat('module.wat', input.value);
            module.resolveNames();
            module.validate();
            var bytes = module.toBinary({}).buffer;
            binaryURL = URL.createObjectURL(new Blob([bytes], {type:application/wasm}));
            download.href = binaryURL;
            download.hidden = false;
            var preview = [];
            for (var i = 0; i < Math.min(bytes.length, 256); ++i)
                preview.push(('0' + bytes[i].toString(16)).slice(-2));
            output.textContent = bytes.length + ' bytes\n' + preview.join(' ') + (bytes.length > 256 ? ' …' : '');
        } catch (error) {
            output.textContent = String(error);
        } finally {
            if (module) module.destroy();
        }
    };
    [label, input, button, output, download].forEach(function (el) { form.appendChild(el); });
    grid.style.display = 'none';
    grid.parentNode.style.cssText = 'position:static;height:auto;overflow:visible;padding:12px';
    grid.parentNode.insertBefore(form, grid);
    document.body.style.overflow = 'auto';
    var header = document.querySelector('header');
    if (header) header.style.position = 'static';
})
