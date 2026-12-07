// Tiger's JavaScriptCore defines array indices without extending the array length.
(function () {
    var define = Object.defineProperty, probe = [];
    define(probe, 0, {value: 1});
    if (probe.length === 1) return;
    Object.defineProperty = function (object, key, descriptor) {
        if (Object.prototype.toString.call(object) !== '[object Array]')
            return define(object, key, descriptor);
        key = String(key);
        var index = key >>> 0, extend = index !== 0xffffffff && String(index) === key && index >= object.length;
        if (extend && !Object.getOwnPropertyDescriptor(object, 'length').writable)
            throw new TypeError('Cannot extend an array with a read-only length');
        if (index !== 0xffffffff && String(index) === key && descriptor.writable && descriptor.enumerable &&
            descriptor.configurable && 'value' in descriptor && !(key in object)) {
            object[key] = descriptor.value;
            return object;
        }
        var result = define(object, key, descriptor);
        if (extend) object.length = index + 1;
        return result;
    };
})();
require('core-js/stable');
require('fast-text-encoding');
require('whatwg-fetch');
