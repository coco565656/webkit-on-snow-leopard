(function (loader) {
    var names = ['Promise', 'fetch', 'URL', 'URLSearchParams', 'Map', 'Set', 'WeakMap', 'WeakSet', 'Symbol', 'ArrayBuffer', 'Uint8Array', 'Uint8ClampedArray',
        'Uint16Array', 'Uint32Array', 'Int8Array', 'Int16Array', 'Int32Array', 'Float32Array', 'Float64Array', 'DataView'];
    var missing = [], loaded = false, wasmHook = false, wasmLoading = false;
    function loadPlatform() {
        if (loaded) return;
        loaded = true;
        for (var i = 0; i < missing.length; ++i) delete window[missing[i]];
        // core-js inspects WebAssembly while installing the platform globals.
        if (wasmHook) { delete window.WebAssembly; wasmHook = false; }
        window.eval(loader.platformSource());
        if (!wasmLoading) installWasm();
    }
    function install(name) {
        if (typeof window[name] !== 'undefined') return;
        missing.push(name);
        Object.defineProperty(window, name, {configurable:true,
            get:function () { loadPlatform(); return window[name]; },
            set:function (value) { delete window[name]; window[name] = value; }});
    }
    for (var i = 0; i < names.length; ++i) install(names[i]);
    function installWasm() {
        if (wasmHook || typeof window.WebAssembly !== 'undefined') return;
        wasmHook = true;
        Object.defineProperty(window, 'WebAssembly', {configurable:true, get:function () {
            wasmHook = false;
            delete window.WebAssembly;
            wasmLoading = true;
            try {
                loadPlatform();
                window.eval(loader.wasmSource());
                return window.WebAssembly;
            } finally { wasmLoading = false; }
        }, set:function(value) { wasmHook = false; delete window.WebAssembly; window.WebAssembly=value; }});
    }
    installWasm();
    var prototype = window.HTMLCanvasElement && HTMLCanvasElement.prototype;
    if (!prototype) return;
    var original = prototype.getContext;
    prototype.getContext = function (kind) {
        if (kind !== 'webgl' && kind !== 'experimental-webgl') return original.apply(this, arguments);
        prototype.getContext = original;
        var nativeContext = original.apply(this, arguments);
        if (nativeContext) return nativeContext;
        loadPlatform();
        window.eval(loader.glSource());
        return prototype.getContext.apply(this, arguments);
    };
})(window.wkTigerRuntime);
(function (loader) {
    delete window.wkTigerRuntime;
    if (typeof document.createElement('video').play === 'function') return;
    function attach(video) {
        if (video.play) return;
        var player = document.createElement('embed'), timer, oldTime = 0, ready = false, request = null, currentURL = '';
        function attr(name) { return video.getAttribute(name); }
        function event(name) {
            var e = document.createEvent('Event');
            e.initEvent(name, false, false);
            video.dispatchEvent(e);
        }
        function source() {
            var sources = video.getElementsByTagName('source');
            if (attr('src')) return attr('src');
            for (var n = 0; n < sources.length; ++n) {
                var mime = sources[n].getAttribute('type');
                if (!mime || /video\/(mp4|quicktime)/i.test(mime)) return sources[n].getAttribute('src');
            }
            return '';
        }
        function property(name, getter, setter) {
            var desc = {configurable:true, get:getter};
            if (setter) desc.set = setter;
            try { Object.defineProperty(video, name, desc); }
            catch (_) {
                video.__defineGetter__(name, getter);
                if (setter) video.__defineSetter__(name, setter);
            }
        }
        function clock(fn) {
            try { return Number(player[fn]()) / Number(player.GetTimeScale()) || 0; } catch (_) { return 0; }
        }
        function commitSource(url) {
            if (player.parentNode) {
                var old = player;
                player = old.cloneNode(false);
                player.setAttribute('src', url);
                old.parentNode.replaceChild(player, old);
            } else {
                player.setAttribute('src', url);
                video.appendChild(player);
            }
        }
        var conversion = null, pending = null;
        function cancelConversion() {
            if (pending) clearInterval(pending);
            pending = null;
            if (conversion) conversion.cancel();
            conversion = null;
        }
        function setSource(url) {
            if (currentURL === url) return;
            cancelConversion();
            currentURL = url;
            ready = false;
            if (request) { var previous = request; request = null; previous.abort(); }
            if (!url) {
                if (player.parentNode) player.parentNode.removeChild(player);
                return;
            }
            var link = document.createElement('a');
            link.href = url;
            if (!/^(https?:|file:)$/.test(link.protocol)) { commitSource(url); return; }
            // Tiger QuickTime cannot negotiate modern HTTPS. WebKit fetches the movie
            // with this document's origin rules and hands the bytes to the inline player.
            var xhr = new XMLHttpRequest();
            request = xhr;
            function fallback() {
                if (request !== xhr) return;
                request = null;
                commitSource(url);
            }
            xhr.onreadystatechange = function () {
                if (request !== xhr || xhr.readyState !== 4) return;
                if (!(link.protocol === 'file:' && xhr.status === 0) && (xhr.status < 200 || xhr.status >= 300)) { fallback(); return; }
                var raw = xhr.responseText, chunks = [], bytes = [];
                var marker = raw.indexOf('avcC');
                var convert = marker >= 0 && (raw.charCodeAt(marker + 5) & 255) > 77;
                for (var i=0; i<raw.length; ++i) {
                    bytes.push(String.fromCharCode(raw.charCodeAt(i) & 255));
                    if (bytes.length === 12288) { chunks.push(convert ? bytes.join('') : btoa(bytes.join(''))); bytes = []; }
                }
                if (bytes.length) chunks.push(convert ? bytes.join('') : btoa(bytes.join('')));
                request = null;
                if (convert) {
                    conversion = loader.decodeMovie(chunks.join(''));
                    if (!conversion) { commitSource(url); return; }
                    pending = setInterval(function () {
                        var data = conversion.result();
                        if (data == null) return;
                        cancelConversion();
                        if (data.length) commitSource('data:video/mp4;base64,' + btoa(data));
                        else commitSource(url);
                    }, 400);
                    return;
                }
                var mime = (xhr.getResponseHeader('Content-Type') || '').split(';')[0];
                commitSource('data:' + (mime === 'video/quicktime' ? mime : 'video/mp4') + ';base64,' + chunks.join(''));
            };
            try {
                xhr.open('GET', link.href, true);
                xhr.overrideMimeType('text/plain; charset=x-user-defined');
                xhr.send(null);
            } catch (_) { fallback(); }
        }
        function sync() {
            var url = source();
            if (!url) { setSource(''); return; }
            player.setAttribute('controller', video.hasAttribute('controls') ? 'true' : 'false');
            player.setAttribute('autoplay', video.hasAttribute('autoplay') ? 'true' : 'false');
            player.setAttribute('loop', video.hasAttribute('loop') ? 'true' : 'false');
            player.setAttribute('width', attr('width') || '100%');
            player.setAttribute('height', attr('height') || '100%');
            setSource(url);
        }
        player.setAttribute('type', 'video/quicktime');
        player.setAttribute('enablejavascript', 'true');
        player.setAttribute('scale', 'aspect');
        if (!video.style.display) video.style.display = 'inline-block';
        if (!video.style.width) video.style.width = (parseInt(attr('width'),10) || 300) + 'px';
        if (!video.style.height) video.style.height = (parseInt(attr('height'),10) || 150) + 'px';
        video.play = function () { player.Play(); };
        video.pause = function () { player.Stop(); };
        video.load = sync;
        property('src', source, function (s) { video.setAttribute('src', s); sync(); });
        property('currentTime', function () { return clock('GetTime'); }, function (t) {
            var scale = Number(player.GetTimeScale());
            if (isFinite(t) && scale > 0) { player.SetTime(Math.max(0, Math.round(t * scale))); event('seeked'); }
        });
        property('duration', function () { return clock('GetDuration'); });
        property('paused', function () { try { return Number(player.GetRate()) === 0; } catch (_) { return true; } });
        property('readyState', function () { return clock('GetDuration') > 0 ? 4 : 0; });
        function dimension(axis) {
            try { var rect = String(player.GetRectangle()).match(/-?\d+/g); return Number(rect[axis+2])-Number(rect[axis]); } catch (_) { return 0; }
        }
        property('videoWidth', function () { return dimension(0); });
        property('videoHeight', function () { return dimension(1); });
        video.addEventListener('DOMAttrModified', function (e) {
            if (e.target === video && /^(src|width|height|autoplay|loop|controls)$/.test(e.attrName)) sync();
        }, false);
        sync();
        timer = window.setInterval(function () {
            if (!document.documentElement.contains(video)) { if (request) request.abort(); cancelConversion(); clearInterval(timer); return; }
            if (!ready && video.readyState) { ready = true; event('loadedmetadata'); event('canplay'); }
            var time = video.currentTime;
            if (time !== oldTime) { oldTime = time; event('timeupdate'); }
        }, 250);
    }
    function scan() {
        var videos = document.getElementsByTagName('video');
        for (var i=0; i<videos.length; ++i) attach(videos[i]);
    }
    document.addEventListener('DOMContentLoaded', scan, false);
    document.addEventListener('DOMNodeInserted', function (e) {
        var node = e.target;
        if (!node || node.nodeType !== 1) return;
        if (/^source$/i.test(node.nodeName)) {
            var video = node.parentNode;
            if (video && /^video$/i.test(video.nodeName)) { attach(video); video.load(); }
        } else if (/^video$/i.test(node.nodeName)) {
            attach(node);
        } else if (node.getElementsByTagName('video').length) {
            setTimeout(scan, 0);
        }
    }, false);
})(window.wkTigerRuntime);
(function () {
    if (window.top !== window || !/^(www\.)?reddit\.com$/.test(location.hostname)) return;
    function style() {
        var head = document.getElementsByTagName('head')[0];
        if (!head || document.getElementById('wk-tiger-reddit-css')) return;
        var css = document.createElement('style');
        css.id = 'wk-tiger-reddit-css';
        css.type = 'text/css';
        css.appendChild(document.createTextNode(
            'svg:not([width]):not([height]){width:1.25em;height:1.25em}' +
            'main img,article img{max-width:100%;height:auto}shreddit-post,shreddit-comment,shreddit-feed{display:block}' +
            'body.wk-tiger-feed > *{display:none!important}body.wk-tiger-feed > #wk-tiger-feed{display:block!important}' +
            '#wk-tiger-feed{background:white;color:#202020;font:16px/1.5 Helvetica,sans-serif;padding:18px;max-width:56em;margin:0 auto}' +
            '#wk-tiger-feed h1{font-size:24px}#wk-tiger-feed li{margin:0.6em 0}#wk-tiger-feed a{color:#174b85;text-decoration:underline}'));
        head.appendChild(css);
    }
    var match = /^\/r\/([a-z0-9_]+)\/?$/i.exec(location.pathname), box, list, urls={}, original=false;
    function update() {
        style();
        if (!match || !document.body || original) return;
        var links = document.querySelectorAll('a[href*="/comments/"]'), items=[];
        for (var i=0;i<links.length;i++) {
            var a=links[i], path=/^\/r\/([^/]+)\/comments\/([a-z0-9]+)\/[^/]+\/?$/i.exec(a.pathname);
            if (!path || path[1].toLowerCase()!==match[1].toLowerCase() ||
                !/^(www\.)?reddit\.com$/.test(a.hostname) || urls[path[2]]) continue;
            var t=(a.textContent||a.getAttribute('aria-label')||'').replace(/^\s+|\s+$/g,'');
            if (!t || /^\d+\s*(comments?)?$/i.test(t)) continue;
            urls[path[2]]=true;
            items.push([a.href,t]);
        }
        if (!items.length) return;
        if (!box) {
            box=document.createElement('div'); box.id='wk-tiger-feed';
            var h=document.createElement('h1'); h.appendChild(document.createTextNode('r/'+match[1])); box.appendChild(h);
            list=document.createElement('ol'); box.appendChild(list);
            var button=document.createElement('button'); button.appendChild(document.createTextNode('Show original page'));
            button.onclick=function(){original=true; document.body.className=document.body.className.replace(/\bwk-tiger-feed\b/g,''); box.style.display='none';};
            box.appendChild(button); document.body.insertBefore(box,document.body.firstChild);
            document.body.className+=' wk-tiger-feed';
        }
        for (var j=0;j<items.length;j++) {
            var li=document.createElement('li'), link=document.createElement('a');
            link.href=items[j][0]; link.appendChild(document.createTextNode(items[j][1]));li.appendChild(link);list.appendChild(li);
        }
    }
    document.addEventListener('DOMContentLoaded',update,false);
    window.addEventListener('load',update,false);
    if(match) {
        var count=0,timer=setInterval(function(){update(); if(original || ++count>=32)clearInterval(timer);},1000);
    }
})();
