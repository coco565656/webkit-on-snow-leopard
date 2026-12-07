(function () {
    function check(condition, description) {
        if (!condition)
            throw new Error(description);
    }

    var observed = [];
    class Parent {
        static get value() { return 13; }
    }
    class Child extends Parent {
        instance = 22;
        static first = observed.push('first');
        static {
            var local = 3;
            let closed = 5;
            this.total = (function () { return local + closed; })() + super.value;
            observed.push(new.target === undefined ? 'block' : 'wrong new.target');
        }
        static last = observed.push('last');
        static
        {
            let local = 99;
            check(local === 99, 'static blocks need distinct scopes');
            check(typeof closed === 'undefined', 'lexical declarations must stay within their block');
        }
        static nameFromClass = Child.name;
        static instanceFromClass = new Child().instance;
    }

    check(Child.total === 21, 'this, super and closure capture');
    check(observed.join(',') === 'first,block,last', 'source order');
    check(Child.nameFromClass === 'Child', 'class lexical name');
    check(Child.instanceFromClass === 22, 'instance fields must be available from static initializers');
    check(!Object.prototype.hasOwnProperty.call(Child, 'null'), 'no synthetic property');
    check(typeof local === 'undefined', 'var remains inside the static block');

    ['class C { static { return; } }',
     'class C { static { arguments; } }',
     'class C { static { (() => arguments)(); } }',
     'class C { static { let await; } }',
     'class C { static { await 1; } }'].forEach(function (source) {
        try {
            eval(source);
        } catch (error) {
            check(error instanceof SyntaxError, 'expected SyntaxError for ' + source);
            return;
        }
        throw new Error('accepted ' + source);
    });

    class Nested {
        static {
            this.count = (function () { return arguments.length; })(1, 2, 3);
        }
    }
    check(Nested.count === 3, 'nested ordinary functions get their own arguments');
    print('CLASS STATIC BLOCKS PASS');
})();
