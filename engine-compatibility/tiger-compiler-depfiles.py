from pathlib import Path

path = Path("/tmp/wk-engine/compiler/bin/ppc-ld64-g++")
source = path.read_text()
insertions = {
    'HAS_MM_FLAG=0\n': 'HAS_MM_FLAG=0\nDEP_MODE=""\nDEP_FILE=""\nDEP_TARGET=""\n',
    '            output) OFILE="$arg" ;;\n': '            output) OFILE="$arg" ;;\n            dep_file) DEP_FILE="$arg" ;;\n            dep_target) DEP_TARGET="$arg" ;;\n',
    '        -M|-MM|-MMD|-MD|-MP) HAS_MM_FLAG=1 ;;\n        -MF|-MQ|-MT) SKIP_NEXT=1; SKIP_MODE="ignore" ;;':
        '        -M|-MM|-MP) HAS_MM_FLAG=1 ;;\n'
        '        -MD|-MMD) DEP_MODE="$arg" ;;\n'
        '        -MF) SKIP_NEXT=1; SKIP_MODE="dep_file" ;;\n'
        '        -MQ|-MT) SKIP_NEXT=1; SKIP_MODE="dep_target" ;;',
    'compile_one() {\n    local src="$1"\n    local outobj="$2"\n':
        'compile_one() {\n    local src="$1"\n    local outobj="$2"\n'
        '    local dep_args=()\n'
        '    if [ -n "$DEP_MODE" ]; then\n'
        '        dep_args=("$DEP_MODE" "${DEP_FILE:-${outobj%.o}.d}" -MT "${DEP_TARGET:-$outobj}")\n'
        '    fi\n',
    '    $COMPILER -quiet \\\n': '    $COMPILER -quiet "${dep_args[@]}" \\\n',
}
for old, new in insertions.items():
    assert source.count(old) == 1, old
    source = source.replace(old, new)
path.write_text(source)
