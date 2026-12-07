(function (compiler) {
    if (!compiler || document.getElementById('wk-wat-editor') || !document.getElementById('split-grid')) return;
    // This version of WebKit skips the WABT site's module script.
    var main=document.getElementById('split-grid'), pane=document.createElement('div');
    pane.id='wk-wat-editor';
    function append(tag,text) { var el=document.createElement(tag); if(text)el.appendChild(document.createTextNode(text)); pane.appendChild(el);return el; }
    var label=append('label','WebAssembly text (WAT)'); label.htmlFor='wk-wat-input';
    var input=append('textarea'); input.id='wk-wat-input';
    input.rows=10; input.style.cssText='display:block;width:95%;font:14px Monaco,monospace;margin:8px 0';
    input.value='(module\n  (func (export "answer") (result i32)\n    i32.const 42))';
    var button=append('button','Convert to WebAssembly'); button.type='button';
    var output=append('pre'); output.id='wk-wat-result'; output.style.cssText='white-space:pre-wrap;word-wrap:break-word';
    var link=append('a','Save WebAssembly binary'); link.style.display='none'; link.setAttribute('download','module.wasm');
    var timer=null;
    function base64(hex) {
        var table='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/', out=[], n=hex.length;
        for(var i=0;i<n;i+=6) {
            var a=parseInt(hex.substr(i,2),16),b=i+2<n?parseInt(hex.substr(i+2,2),16):0,c=i+4<n?parseInt(hex.substr(i+4,2),16):0;
            out.push(table.charAt(a>>2),table.charAt(((a&3)<<4)|(b>>4)),i+2<n?table.charAt(((b&15)<<2)|(c>>6)):'=',i+4<n?table.charAt(c&63):'=');
        } return out.join('');
    }
    button.onclick=function(){
        link.style.display='none';
        if(!compiler.compile(input.value)){output.textContent='Could not start conversion (maximum 128 KiB of text).';return;}
        button.disabled=true; output.textContent='Converting…';
        timer=setInterval(function(){
            var reply=compiler.result(); if(reply==null)return;
            clearInterval(timer);timer=null;button.disabled=false;
            reply=String(reply);var body=reply.substring(reply.indexOf('\n')+1);
            if(reply.indexOf('ok\n')!==0){output.textContent=body;return;}
            output.textContent=(body.length/2)+' bytes\n'+body.substring(0,256).replace(/(..)/g,'$1 ')+(body.length>256?'…':'');
            link.href='data:application/wasm;base64,'+base64(body);link.style.display='inline';
        },100);
    };
    window.addEventListener('unload',function(){if(timer){clearInterval(timer);compiler.cancel();}},false);
    pane.style.cssText='display:block;position:static;background:white;color:#222;padding:16px;font:15px Helvetica,sans-serif';
    // Place the editor outside the grid, which relies on unsupported CSS.
    document.body.appendChild(pane); main.style.display='none';
    document.body.style.cssText+=';display:block;height:auto;overflow:auto';
    var header=document.getElementsByTagName('header')[0];if(header)header.style.cssText+=';position:static;height:auto';
})(window.wkWatCompiler);
