from pathlib import Path

file = Path("/tmp/wk-engine/jsc-field-source/Source/JavaScriptCore/bytecode/ArrayProfile.h")
source = file.read_text()
for field in ("MayStoreToHole", "OutOfBounds"):
    source = source.replace(f"bool* addressOf{field}()", f"uint8_t* addressOf{field}()")
for field in ("mayStoreToHole", "outOfBounds", "mayInterceptIndexedAccesses", "usesOriginalArrayStructures", "didPerformFirstRunPruning"):
    old = f"bool m_{field} "
    assert source.count(old) == 1
    source = source.replace(old, f"uint8_t m_{field} ")
file.write_text(source)
