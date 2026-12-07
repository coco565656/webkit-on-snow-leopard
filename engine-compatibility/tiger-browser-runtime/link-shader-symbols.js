proto.mergeSymbols = function (object) {
    var kinds = ['uniform', 'attribute', 'varying'];
    var add = ['addUniform', 'addAttribute', 'addVarying'];
    var addresses = Object.create(null);
    for (var k = 0; k < kinds.length; ++k) {
        var kind = kinds[k], entries = object.symbols[kind].entries;
        var table = this.symbols[kind], next = 0;
        Object.keys(table).forEach(function (name) {
            next = Math.max(next, table[name].pos + table[name].slots);
        });
        var remap = addresses[kind] = [];
        Object.keys(entries).forEach(function (key) {
            var entry = entries[key], type = entry.getType();
            var start = Number(entry.out.split('@')[1]), slots = type.slots;
            var symbol = Object.prototype.hasOwnProperty.call(table, entry.name) && table[entry.name];
            if (!symbol) {
                symbol = this.symbols[add[k]](entry.name, next, slots, type.size / slots);
                next += slots;
            } else if (symbol.slots !== slots || symbol.components !== type.size / slots) {
                throw new Error('Incompatible declarations for ' + entry.name);
            }
            for (var i = 0; i < slots; ++i)
                remap[start + i] = symbol.pos + i;
        }, this);
    }
    var saved = new Map();
    for (var i = 0; i < object.code.length; ++i) {
        var ins = object.code[i];
        if (!(ins instanceof IrInstruction)) continue;
        [ins.d, ins.s1, ins.s2, ins.s3].forEach(function (operand) {
            if (!operand || saved.has(operand)) return;
            var mapping = addresses[operand.name];
            if (mapping && mapping[operand.address] !== undefined) {
                saved.set(operand, operand.address);
                operand.address = mapping[operand.address];
            }
        });
    }
    return function () { saved.forEach(function (address, operand) { operand.address = address; }); };
};
