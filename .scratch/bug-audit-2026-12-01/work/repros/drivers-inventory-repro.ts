import {createApps} from '../../e2e/src/drivers/apps';
import {FakeClock} from '../../e2e/src/core/clock';
import {createRegistry} from '../../e2e/src/drivers/registry';
import {strict as assert} from 'node:assert';
const clock = new FakeClock();
const pid=99, ownerWindow=41, createdWindow=42;
const start='Tue Dec 1 10:00:00 2026';
const app={pid,bundle:'com.google.Chrome',name:'Google Chrome',activationPolicy:'regular' as const};
const base={pid,bundle:app.bundle,onscreen:true,layer:0,alpha:1,frame:{x:0,y:0,w:400,h:300}};
let snapshot=true,closed:number|null=null;
const proc={run:async(argv:string[])=>({argv,exit:0,signal:null,stdout:argv[0]==='ps'?start:'',stderr:'',ms:0,timedOut:false})} as any;
const kh={appList:async()=>[app], windows:async()=>{
  if(snapshot){snapshot=false;return [];} // The kh helper emits [] if its CG call returned nil.
  return [{...base,id:ownerWindow,title:'koko-e2e-B.tab'},{...base,id:createdWindow,title:clock.now()<800?'New Tab':'koko-e2e-B'}].filter(w=>w.id!==closed);
},close:async(id:number)=>{closed=id;}} as any;
const registry=createRegistry({proc,kh,runId:'synthetic',clock,persist:async()=>{}});
// Only Chrome's direct script is exercised. It needs no temp folder.
const apps=createApps({proc,kh,clock,which:()=>null,registry:{...registry,runTmp:async()=>'/unused'}});
const acquired=await apps.newWindow('chrome','B');
const result=await apps.closeWindow(acquired);
console.log(JSON.stringify({ownerWindow,createdWindow,registered:acquired.cg,closeTarget:closed,result}));
assert.notEqual(closed,ownerWindow,'owner Chrome window was closed');
