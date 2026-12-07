#include "wasm3.h"
#include <stdio.h>
#include <stdlib.h>

static unsigned imported_value;

m3ApiRawFunction(record_argument)
{
    m3ApiGetArg(uint32_t, argument);
    imported_value = argument;
    m3ApiSuccess();
}

static int run_module(IM3Environment environment, const char *path, const char *export_name, int imports)
{
    unsigned char bytes[16384];
    FILE *file = fopen(path, "rb");
    if (!file)
        return 1;
    size_t count = fread(bytes, 1, sizeof(bytes), file);
    int complete = feof(file) && !ferror(file);
    fclose(file);
    if (!complete)
        return 2;

    IM3Runtime runtime = m3_NewRuntime(environment, 64 * 1024, NULL);
    if (!runtime)
        return 3;
    IM3Module module = NULL;
    IM3Function function = NULL;
    M3Result result = m3_ParseModule(environment, &module, bytes, count);
    if (!result)
        result = m3_LoadModule(runtime, module);
    if (!result && imports)
        result = m3_LinkRawFunction(module, "my_namespace", "imported_func", "v(i)", record_argument);
    if (!result)
        result = m3_FindFunction(&function, runtime, export_name);
    if (!result)
        result = m3_CallV(function);
    uint32_t returned = 0;
    if (!result && !imports)
        result = m3_GetResultsV(function, &returned);
    if (result)
        fprintf(stderr, "%s: %s\n", path, result);
    else if (imports)
        printf("MDN imported argument: %u\n", imported_value);
    else
        printf("WebAssembly little-endian load: 0x%08x\n", returned);
    m3_FreeRuntime(runtime);
    if (result)
        return 4;
    return imports ? imported_value != 42 : returned != 0x04030201;
}

int main(void)
{
    IM3Environment environment = m3_NewEnvironment();
    if (!environment)
        return 1;
    int result = run_module(environment, "mdn-simple.wasm", "exported_func", 1);
    if (!result)
        result = run_module(environment, "little-endian.wasm", "run", 0);
    m3_FreeEnvironment(environment);
    return result;
}
