import { rollup } from 'rollup';
import babel from '@babel/core';
import fs from 'node:fs';

const bundle = await rollup({input:'node_modules/@shaderfrog/glsl-parser/preprocessor/index.js'});
const {output} = await bundle.generate({format:'iife', name:'wkTigerGLSL', exports:'named',
    generatedCode:'es5'});
const result = babel.transformSync(output[0].code, {
    sourceType:'script',
    presets:[['@babel/preset-env', {targets:{safari:'4'}, modules:false}]],
    comments:false, compact:true
});
fs.writeFileSync('../TigerShaderPreprocessor.js', result.code);
