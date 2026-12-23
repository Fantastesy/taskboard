const fs=require('fs'),vm=require('vm');const src=fs.readFileSync(process.argv[2],'utf8');
const a=src.slice(src.indexOf('\napply_mode() {'));let js=a.slice(a.indexOf('plasma_script "')+15);js=js.slice(0,js.indexOf('\n}"')+2);
function lauf(others,only){const ID='tb',log=[];const w=n=>({n,remove(){log.push('weg:'+n)},writeConfig(k,v){log.push(k+'='+v)}});
 const own=w('widget'),rest=Array.from({length:others},(_,i)=>w('r'+i));
 const p={widgets:id=>id?[own]:[own,...rest],remove(){log.push('leiste weg')}};
 const d={screen:0,widgets:()=>[],addWidget(){log.push('neu');return w('neu')}};
 vm.runInNewContext(js.replace('$PLUGIN_ID',ID).replace('$m','both').replace('${2:-0}',only).replace('$SHORTCUT','X'),{panels:()=>[p],desktops:()=>[d],screenGeometry:()=>({width:1920})});return log.join(',');}
const r=[lauf(5,'1'),lauf(0,'1')];console.log(r);
console.log(r[0]===''&&r[1].startsWith('weg:widget,leiste weg,neu')?'ok   Setup: Taskleiste bleibt, alte Seitenleiste wird umgebaut':'FAIL');
