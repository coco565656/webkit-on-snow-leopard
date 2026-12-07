case '+=': case '-=': case '*=': case '/=':
case '%=': case '&=': case '|=': case '^=': case '<<=': case '>>=':
    var binary = new AstExpression(this.oper.slice(0, -1), se[0], se[1]);
    binary.setLocation(this.getLocation());
    binary.ir_generate(state, irs, 2, true);
    var assignment = new AstExpression('=', se[0], binary);
    assignment.setLocation(this.getLocation());
    assignment.ir_assign(state, irs, true);
    this.Type = se[0].Type;
    this.Dest = se[0].Dest;
    break;
