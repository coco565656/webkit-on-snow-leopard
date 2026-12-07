const fs = require('fs');
const babel = require('@babel/core');
const filename = process.argv[2];
const result = babel.transformFileSync(filename, {
    sourceType: 'script', compact: false, comments: true,
    plugins: [require.resolve('@babel/plugin-transform-member-expression-literals'), require.resolve('@babel/plugin-transform-property-literals')]
});
fs.writeFileSync(filename, result.code);
