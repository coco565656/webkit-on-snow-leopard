from pathlib import Path

source = Path("Source/JavaScriptCore")

def update(name, old, new):
    path = source / name
    text = path.read_text()
    assert text.count(old) == 1, (name, old, text.count(old))
    path.write_text(text.replace(old, new))

modes = "parser/ParserModes.h"
update(modes, "    ClassFieldInitializerMode         = 19,",
              "    ClassFieldInitializerMode         = 19,\n    ClassStaticBlockMode              = 20,")
update(modes, "        SourceParseMode::ClassFieldInitializerMode).contains(parseMode);",
              "        SourceParseMode::ClassFieldInitializerMode,\n        SourceParseMode::ClassStaticBlockMode).contains(parseMode);")
path = source / modes
before, method_section = path.read_text().split("ALWAYS_INLINE bool isMethodParseMode", 1)
method_section = method_section.replace(
    "        SourceParseMode::AsyncGeneratorWrapperMethodMode).contains(parseMode);",
    "        SourceParseMode::AsyncGeneratorWrapperMethodMode,\n        SourceParseMode::ClassStaticBlockMode).contains(parseMode);",
    1,
)
path.write_text(before + "ALWAYS_INLINE bool isMethodParseMode" + method_section)

scope = "parser/Parser.h"
update(scope, "    void setSourceParseMode(SourceParseMode mode)\n    {",
              "    void setSourceParseMode(SourceParseMode mode)\n    {\n        m_isClassStaticBlock = mode == SourceParseMode::ClassStaticBlockMode;")
update(scope, """        case SourceParseMode::ClassFieldInitializerMode:
            setIsFunction();""",
              """        case SourceParseMode::ClassFieldInitializerMode:
        case SourceParseMode::ClassStaticBlockMode:
            setIsFunction();""")
update(scope, "    bool isFunctionBoundary() const { return m_isFunctionBoundary; }",
              "    bool isFunctionBoundary() const { return m_isFunctionBoundary; }\n    bool isClassStaticBlock() const { return m_isClassStaticBlock; }")
update(scope, "    bool isDisallowedIdentifierAwait(const JSToken& token)",
              """    bool isWithinClassStaticBlockForArguments()
    {
        unsigned index = m_scopeStack.size();
        while (index) {
            const auto& scope = m_scopeStack[--index];
            if (scope.isClassStaticBlock())
                return true;
            if (scope.isFunctionBoundary() && !scope.isArrowFunctionBoundary())
                return false;
        }
        return false;
    }

    bool isDisallowedIdentifierAwait(const JSToken& token)""")
update(scope, "currentScope()->isAsyncFunctionBoundary() || m_scriptMode == JSParserScriptMode::Module);",
              "currentScope()->isAsyncFunctionBoundary() || currentFunctionScope()->isClassStaticBlock() || m_scriptMode == JSParserScriptMode::Module);")
update(scope, "    const char* disallowedIdentifierAwaitReason()\n    {",
              "    const char* disallowedIdentifierAwaitReason()\n    {\n        if (currentFunctionScope()->isClassStaticBlock())\n            return \"in a class static block\";")
path = source / scope
text = path.read_text()
begin = text.index("    bool m_isArrowFunction")
text = text[:begin] + "    bool m_isClassStaticBlock { false };\n" + text[begin:]
path.write_text(text.replace("const auto& scope = m_scopeStack[--index];", "auto& scope = m_scopeStack[--index];"))

parser = "parser/Parser.cpp"
update(parser, '    semanticFailIfFalse(currentScope()->isFunction(), "Return statements are only valid inside functions");',
               '    semanticFailIfFalse(currentScope()->isFunction(), "Return statements are only valid inside functions");\n    semanticFailIfTrue(currentFunctionScope()->isClassStaticBlock(), "Return statements are not allowed in class static blocks");')
update(parser, """    case SourceParseMode::MethodMode:
        return "method";""",
               """    case SourceParseMode::MethodMode:
        return "method";
    case SourceParseMode::ClassStaticBlockMode:
        return "class static block";""")
update(parser, """    case SourceParseMode::GetterMode:
    case SourceParseMode::SetterMode:
    case SourceParseMode::NormalFunctionMode:
    case SourceParseMode::MethodMode:""",
               """    case SourceParseMode::GetterMode:
    case SourceParseMode::SetterMode:
    case SourceParseMode::NormalFunctionMode:
    case SourceParseMode::ClassStaticBlockMode:
    case SourceParseMode::MethodMode:""")
update(parser, """    TreeFormalParameterList parameterList = context.createFormalParameterList();
    SetForScope<FunctionParsePhase> functionParsePhasePoisoner""",
               """    TreeFormalParameterList parameterList = context.createFormalParameterList();
    if (mode == SourceParseMode::ClassStaticBlockMode) {
        functionInfo.parameterCount = 0;
        return parameterList;
    }
    SetForScope<FunctionParsePhase> functionParsePhasePoisoner""")
update(parser, """            } else
                tag = ClassElementTag::Static;
        }

        // FIXME: Figure out a way to share more code with parseProperty.""",
               """            } else if (match(OPENBRACE)) {
                ParserFunctionInfo<TreeBuilder> block;
                block.name = &m_vm.propertyNames->nullIdentifier;
                failIfFalse(parseFunctionInfo(context, FunctionNameRequirements::Unnamed, SourceParseMode::ClassStaticBlockMode,
                    false, ConstructorKind::None, SuperBinding::Needed, tokenStart(), block, FunctionDefinitionType::Method),
                    "Cannot parse class static block");
                // The offsets are reparsed in the static initializer in source order.
                TreeProperty property = context.createProperty(&m_vm.propertyNames->nullIdentifier, 0, type,
                    PropertyNode::Unknown, true, SuperBinding::NotNeeded, InferName::Disallowed, ClassElementTag::Static);
                if (classElementsTail)
                    classElementsTail = context.createPropertyList(methodLocation, property, classElementsTail);
                else
                    classElements = classElementsTail = context.createPropertyList(methodLocation, property);
                continue;
            } else
                tag = ClassElementTag::Static;
        }

        // FIXME: Figure out a way to share more code with parseProperty.""")
update(parser, """            ASSERT(ident);
            next();
            if (match(SEMICOLON) || match (EQUAL) || match(CLOSEBRACE) || m_lexer->hasLineTerminatorBeforeToken())
                goto validField;""",
               """            ASSERT(ident);
            next();
            if (match(OPENBRACE)) {
                auto start = tokenStartPosition();
                auto blockLocation = tokenLocation();
                ParserFunctionInfo<TreeBuilder> block;
                block.name = &m_vm.propertyNames->nullIdentifier;
                failIfFalse(parseFunctionInfo(context, FunctionNameRequirements::Unnamed, SourceParseMode::ClassStaticBlockMode,
                    false, ConstructorKind::None, SuperBinding::Needed, tokenStart(), block, FunctionDefinitionType::Method),
                    "Cannot parse class static block");
                auto end = lastTokenEndPosition();
                auto function = context.createFunctionExpr(blockLocation, block);
                auto call = context.makeStaticBlockFunctionCallNode(blockLocation, function, end, start, end);
                context.appendStatement(sourceElements, context.createExprStatement(blockLocation, call, start, end.line));
                continue;
            }
            if (match(SEMICOLON) || match (EQUAL) || match(CLOSEBRACE) || m_lexer->hasLineTerminatorBeforeToken())
                goto validField;""")
update(parser, """    case AWAIT:
        if (m_parserState.functionParsePhase == FunctionParsePhase::Parameters)""",
               """    case AWAIT:
        semanticFailIfTrue(currentFunctionScope()->isClassStaticBlock(), "Cannot use 'await' in a class static block");
        if (m_parserState.functionParsePhase == FunctionParsePhase::Parameters)""")
update(parser, """    identifierExpression:
        JSTextPosition start = tokenStartPosition();
        const Identifier* ident = m_token.m_data.ident;""",
               """    identifierExpression:
        JSTextPosition start = tokenStartPosition();
        const Identifier* ident = m_token.m_data.ident;
        semanticFailIfTrue(*ident == m_vm.propertyNames->arguments && isWithinClassStaticBlockForArguments(),
            "Cannot reference 'arguments' in a class static block");""")

nodes = "parser/Nodes.h"
update(nodes, "    class FunctionCallResolveNode final :",
              """    class StaticBlockFunctionCallNode final : public ExpressionNode, public ThrowableExpressionData {
    public:
        StaticBlockFunctionCallNode(const JSTokenLocation&, ExpressionNode*, const JSTextPosition&, const JSTextPosition&, const JSTextPosition&);

    private:
        RegisterID* emitBytecode(BytecodeGenerator&, RegisterID* = nullptr) final;
        bool isFunctionCall() const final { return true; }
        ExpressionNode* m_function;
    };

    class FunctionCallResolveNode final :""")
update("parser/NodeConstructors.h", "    inline FunctionCallResolveNode::FunctionCallResolveNode(",
       """    inline StaticBlockFunctionCallNode::StaticBlockFunctionCallNode(const JSTokenLocation& location, ExpressionNode* function, const JSTextPosition& divot, const JSTextPosition& start, const JSTextPosition& end)
        : ExpressionNode(location)
        , ThrowableExpressionData(divot, start, end)
        , m_function(function)
    {
    }

    inline FunctionCallResolveNode::FunctionCallResolveNode(""")
update("parser/ASTBuilder.h", "    ExpressionNode* makeFunctionCallNode(const JSTokenLocation&",
       """    ExpressionNode* makeStaticBlockFunctionCallNode(const JSTokenLocation& location, ExpressionNode* function, const JSTextPosition& divot, const JSTextPosition& start, const JSTextPosition& end)
    {
        return new (m_parserArena) StaticBlockFunctionCallNode(location, function, divot, start, end);
    }
    ExpressionNode* makeFunctionCallNode(const JSTokenLocation&""")
update("parser/SyntaxChecker.h", "    ExpressionType createFunctionExpr(const JSTokenLocation&",
       """    ExpressionType makeStaticBlockFunctionCallNode(const JSTokenLocation&, ExpressionType, const JSTextPosition&, const JSTextPosition&, const JSTextPosition&)
    {
        return FunctionExpr;
    }
    ExpressionType createFunctionExpr(const JSTokenLocation&""")
update("bytecompiler/NodesCodegen.cpp", "RegisterID* FunctionCallResolveNode::emitBytecode(",
       """RegisterID* StaticBlockFunctionCallNode::emitBytecode(BytecodeGenerator& generator, RegisterID* dst)
{
    RefPtr<RegisterID> homeObject = emitHomeObjectForCallee(generator);
    RefPtr<RegisterID> function = generator.emitNode(m_function);
    emitPutHomeObject(generator, function.get(), homeObject.get());
    CallArguments arguments(generator, nullptr);
    generator.move(arguments.thisRegister(), generator.thisRegister());
    return generator.emitCall(generator.finalDestination(dst), function.get(), NoExpectedFunction, arguments,
        divot(), divotStart(), divotEnd(), DebuggableCall::No);
}

RegisterID* FunctionCallResolveNode::emitBytecode(""")
