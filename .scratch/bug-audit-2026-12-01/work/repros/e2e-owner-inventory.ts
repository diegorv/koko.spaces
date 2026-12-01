import {readFileSync,rmSync} from 'node:fs';
import {join} from 'node:path';
import {main} from '../../e2e/src/run';
import {setup,runDir} from '../../e2e/src/safety/run-harness';
import {FakeMac,answered} from '../../e2e/src/safety/fake-mac';
import {testScenario} from '../../e2e/src/safety/session-harness';
const snapshotArgv = 'ps -A -o pid=,lstart=,comm=';
for (const inventoryFailed of [false,true]) {
  const mac = new FakeMac();
  const row = {pid:701,bundle:'dev.herdr.app'};
  const started = 'Tue Nov 24 10:00:00 2026';
  mac.apps.push(row); mac.processes.set(row.pid,started);
  const h = setup(mac,argv => argv.join(' ')===snapshotArgv ? (inventoryFailed ? answered('',1,'temporary read failure') : answered(`701 ${started} /Applications/Herdr.app/Contents/MacOS/Herdr\n`)) : undefined);
  const s = testScenario({start:'nothing',steps:[{run:async()=> {mac.apps.splice(mac.apps.indexOf(row),1); mac.processes.delete(row.pid)}}]});
  h.deps.loadScenarios = async()=>[{scenario:s,file:'desk.scenario.ts'}];
  try {
    const code=await main([], {E2E_LIVE:'1'},h.deps);
    const report=JSON.parse(readFileSync(join(runDir(mac),'report.json'),'utf8'));
    const c=report.scenarios[0].steps[0].checks.find((x:any)=>x.name==='desk.protected-apps-running');
    console.log(JSON.stringify({inventoryFailed,code,status:c.status,actual:c.actual}));
    if(inventoryFailed && code===0) process.exitCode=1;
  } finally {rmSync(mac.home,{recursive:true,force:true})}
}
