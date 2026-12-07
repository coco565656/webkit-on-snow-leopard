from pathlib import Path
import re

root = Path(__file__).resolve().parent / "private-fields-source/Source/JavaScriptCore"

def edit(path, old, new, count=1):
    target = root / path
    source = target.read_text()
    assert source.count(old) == count, (path, old)
    target.write_text(source.replace(old, new))

edit("builtins/BuiltinNames.h", "    macro(instanceFieldInitializer) ", "    macro(instanceFieldInitializer) \\\n    macro(createPrivateSymbol)")
edit("bytecode/LinkTimeConstant.h", "    v(callFunction, nullptr) \\", "    v(callFunction, nullptr) \\\n    v(createPrivateSymbol, nullptr)")
edit("bytecode/UnlinkedFunctionExecutable.cpp", "EvalContextType::None, nullptr, classFieldLocations)", "EvalContextType::None, nullptr, nullptr, classFieldLocations)")

# The nearby revision uses classFieldLocations for both instance and static fields.
target = root / "bytecompiler/NodesCodegen.cpp"
source = target.read_text()
reject = target.with_suffix(".cpp.rej").read_text()
declaration = reject[reject.index("+void PropertyListNode::emitDeclarePrivateFieldNames"):reject.index(" RegisterID* PropertyListNode::emitBytecode")]
source = source.replace("RegisterID* PropertyListNode::emitBytecode", "\n".join(line[1:] for line in declaration.splitlines()) + "\nRegisterID* PropertyListNode::emitBytecode", 1)
target.write_text(source)
edit("parser/ASTBuilder.h", "dot->base(), dot->identifier(), args, divot", "dot->base(), dot->identifier(), dot->type(), args, divot", 3)
target = root / "parser/NodeConstructors.h"
source = target.read_text()
for name in ("CallFunctionCallDotNode", "ApplyFunctionCallDotNode"):
    pattern = r"(inline " + name + r"::" + name + r"\([^\n]*?const Identifier& ident, )(ArgumentsNode\* args)"
    source, count = re.subn(pattern, r"\1DotType type, \2", source)
    assert count == 1
assert source.count(": FunctionCallDotNode(location, base, ident, args") == 2
target.write_text(source.replace(": FunctionCallDotNode(location, base, ident, args", ": FunctionCallDotNode(location, base, ident, type, args"))

target = root / "parser/Nodes.h"
source = target.read_text()
start = source.index("    class PropertyNode")
field = source.index("        bool hasComputedName() const", start)
target.write_text(source[:field] + "        bool isPrivate() const { return m_type & Private; }\n" + source[field:])
edit("parser/Parser.cpp", '''                semanticFailIfTrue(*ident == propertyNames.constructor, "Cannot declare class field named 'constructor'");
''', '''                semanticFailIfTrue(*ident == propertyNames.constructor, "Cannot declare class field named 'constructor'");
                semanticFailIfTrue(*ident == propertyNames.constructorPrivateField, "Cannot declare private class field named '#constructor'");
''')
target = root / "parser/Parser.cpp"
source = target.read_text()
start = source.index("Parser<LexerType>::parseClassFieldInitializerSourceElements")
case = source.index("        case STRING:", start)
target.write_text(source[:case] + '''        case PRIVATENAME:
            type = DefineFieldNode::Type::PrivateName;
            FALLTHROUGH;
''' + source[case:])
edit("parser/Parser.h", "Optional<int> functionConstructorParametersEndPosition, const Vector<JSTextPosition>* classFieldLocations)\n{\n    int errLine;", "Optional<int> functionConstructorParametersEndPosition, const VariableEnvironment* variablesUnderTDZ, const Vector<JSTextPosition>* classFieldLocations)\n{\n    int errLine;")
edit("parser/Parser.h", "    auto parseResult = parseInner(calleeName", """    if (isEvalNode<ParsedNode>() && variablesUnderTDZ && variablesUnderTDZ->privateNamesSize()) {
        currentScope()->setIsPrivateNameScope();
        variablesUnderTDZ->copyPrivateNamesTo(currentScope()->lexicalVariables());
    }

    auto parseResult = parseInner(calleeName""")
edit("parser/Parser.h", "    const Vector<JSTextPosition>* classFieldLocations = nullptr,", "    const VariableEnvironment* variablesUnderTDZ = nullptr,\n    const Vector<JSTextPosition>* classFieldLocations = nullptr,")
edit("parser/Parser.h", "ParsingContext::Program, WTF::nullopt, classFieldLocations);", "ParsingContext::Program, WTF::nullopt, variablesUnderTDZ, classFieldLocations);", 2)
