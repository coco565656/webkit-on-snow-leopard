import concurrent.futures,json,subprocess,pathlib,shlex,os
from pathlib import Path
base=Path('/build/ppc-tiger-xcompiler')
w=Path('/build/wabt')
out=Path('/build/assembly');out.mkdir(exist_ok=True)
cfg=w/'build/include/wabt/config.h'
import re
s=cfg.read_text()
for k,v in [('WABT_BIG_ENDIAN',1),('SIZEOF_LONG',4),('SIZEOF_SIZE_T',4),('SIZEOF_SSIZE_T',4),('HAVE_SSE2',0)]:
 s=re.sub(r'(#define '+k+r') \d+',r'\g<1> '+str(v),s)
cfg.write_text(s)
lib='/usr/lib/x86_64-linux-gnu'
args=[lib+'/ld-linux-x86-64.so.2','--library-path',lib,str(base/'bin/cc1plus'),'-quiet','-fPIC','-fno-exceptions','-mmacosx-version-min=10.4','-mcpu=7400','-std=c++17','-O1','-D__STDC_FORMAT_MACROS=1','-D__STDC_LIMIT_MACROS=1']
for i in ['gcc','c++','c++/powerpc-apple-darwin8','c++/c_global','c++/backward','.']:
 args+=['-isystem',str(base/'include'/i)]
args+=['-isystem',str(base/'sdk/MacOSX10.4u.sdk/usr/include')]
units=[r for r in json.loads((w/'build/compile_commands.json').read_text()) if 'CMakeFiles/wabt.dir/' in r['command'] or r['file'].endswith('/wat2wasm.cc')]
units = [dict(file="/build/wabt/src/g4-hashtable.cc", command="cc")]
def build(r):
 f=Path(r['file']); stem=str(f.relative_to(w)).replace('/','_')
 dest=out/(stem+'.s')
 if dest.exists():return True
 cmd=args+[x for x in shlex.split(r['command']) if x.startswith('-I')]+[str(f),'-o',str(dest)+'.raw']
 result=subprocess.run(cmd,stderr=subprocess.PIPE)
 if result.returncode: print(stem,result.stderr.decode(errors='replace')[:900],flush=True);return False
 for tool,inp,op in [('fix_exc_ld64.py',str(dest)+'.raw',str(dest)+'.tmp'),('ppc-darwin-fixup.py',str(dest)+'.tmp',str(dest))]:
  subprocess.run(['python3',str(base/'scripts'/tool),inp,op],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
 print(stem,'OK',flush=True);return True
with concurrent.futures.ThreadPoolExecutor(3) as pool: success=list(pool.map(build,units))
print('compiled',sum(success),'of',len(success))
