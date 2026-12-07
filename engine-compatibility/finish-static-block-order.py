from pathlib import Path

root = Path(__file__).resolve().parent / "static-block-source/Source/JavaScriptCore"

def edit(path, old, new):
    file = root / path
    source = file.read_text()
    assert source.count(old) == 1, (path, old)
    file.write_text(source.replace(old, new))

edit("parser/Nodes.h",
     "RegisterID* emitBytecode(BytecodeGenerator&, RegisterID*, RegisterID*, Vector<JSTextPosition>*);",
     "RegisterID* emitBytecode(BytecodeGenerator&, RegisterID*, RegisterID*, Vector<JSTextPosition>*, Vector<JSTextPosition>*);")
edit("parser/Nodes.h", "return emitBytecode(generator, dst, nullptr, nullptr);",
     "return emitBytecode(generator, dst, nullptr, nullptr, nullptr);")
edit("bytecompiler/BytecodeGenerator.h", "Vector<JSTextPosition>& instanceFieldLocations)",
     "Vector<JSTextPosition>& instanceFieldLocations, Vector<JSTextPosition>& staticFieldLocations)")
edit("bytecompiler/BytecodeGenerator.h", "return n->emitBytecode(*this, constructor, prototype, &instanceFieldLocations);",
     "return n->emitBytecode(*this, constructor, prototype, &instanceFieldLocations, &staticFieldLocations);")

path = root / "bytecompiler/NodesCodegen.cpp"
source = path.read_text()
source = source.replace("Vector<JSTextPosition>* instanceFieldLocations)", "Vector<JSTextPosition>* instanceFieldLocations, Vector<JSTextPosition>* staticFieldLocations)", 1)
source = source.replace("    Vector<JSTextPosition> staticFieldLocations;\n", "", 1)
assert source.count("staticFieldLocations.append(p->position())") == 2
source = source.replace("staticFieldLocations.append(p->position())", "staticFieldLocations->append(p->position())")
start = source.index("    if (!staticFieldLocations.isEmpty())")
end = source.index("    return dstOrConstructor;", start)
initialize_static = source[start:end].replace("dstOrConstructor", "constructor.get()").replace(
    "false /*FIXME: is the class heritage even needed here?*/", "false")
source = source[:start] + source[end:]
anchor = "    if (m_classElements) {\n        Vector<JSTextPosition> instanceFieldLocations;"
assert source.count(anchor) == 1
source = source.replace(anchor, "    Vector<JSTextPosition> staticFieldLocations;\n" + anchor, 1)
source = source.replace("prototype.get(), instanceFieldLocations);", "prototype.get(), instanceFieldLocations, staticFieldLocations);", 1)
start = source.index("    if (m_needsLexicalScope) {\n        if (!m_name.isNull())")
end = source.index("    return generator.move(generator.finalDestination(dst, constructor.get())", start)
source = source[:start] + """    if (m_needsLexicalScope && !m_name.isNull()) {
        Variable classNameVar = generator.variable(m_name);
        RELEASE_ASSERT(classNameVar.isResolved());
        RefPtr<RegisterID> scope = generator.emitResolveScope(nullptr, classNameVar);
        generator.emitPutToScope(scope.get(), classNameVar, constructor.get(), ThrowIfNotFound, InitializationMode::Initialization);
    }

""" + initialize_static + """    if (m_needsLexicalScope)
        generator.popLexicalScope(this);

""" + source[end:]
path.write_text(source)
