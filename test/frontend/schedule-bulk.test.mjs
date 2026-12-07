import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);

test('multiple independently edited entries are submitted in one bulk request', async () => {
  const react = require('react');
  let index = 0;
  const state = [];
  const hooks = {...react, useState(initial) { const i=index++; if (!(i in state)) state[i]=typeof initial === 'function' ? initial() : initial; return [state[i], next=>{state[i]=typeof next==='function'?next(state[i]):next;}]; }, useEffect() {}};
  const posted = [];
  globalThis.__bulkTest = {useSettings:()=>({settings:{schedule_start:'08:00',schedule_end:'16:00',lesson_duration:60},loaded:true,loading:false,error:''}), post:async(...args)=>posted.push(args), get:async()=>({data:[]})};
  const result = await build({entryPoints:['src/Components/KelolaJadwalLab/AddJadwalLab.jsx'],bundle:true,platform:'node',format:'cjs',write:false,jsx:'automatic',external:['react','react/jsx-runtime'],plugins:[{name:'boundaries',setup(b){
    b.onResolve({filter:/Context\/SettingsContext$/},()=>({path:'settings',namespace:'test'}));
    b.onResolve({filter:/utils\/api$/},()=>({path:'api',namespace:'test'}));
    b.onResolve({filter:/react-router-dom$/},()=>({path:'router',namespace:'test'}));
    b.onResolve({filter:/utils\/useTitle$/},()=>({path:'title',namespace:'test'}));
    b.onResolve({filter:/(Layouts\/Dashboard|FormContainer)$/},()=>({path:'layout',namespace:'test'}));
    b.onLoad({filter:/.*/,namespace:'test'},({path})=>({contents:path==='settings'?'export const useSettings=globalThis.__bulkTest.useSettings;':path==='api'?'export const {post,get}=globalThis.__bulkTest;':path==='router'?'export const useNavigate=()=>()=>{};':path==='title'?'export default ()=>{};':'export default function Layout({children}) {return children;}'}));
  }}]});
  const mod={exports:{}};
  new Function('require','module','exports',result.outputFiles[0].text)(name=>name==='react'?hooks:require(name),mod,mod.exports);
  delete globalThis.__bulkTest;
  const form=()=>{index=0;return mod.exports.default().props.children;};
  const nodes=(node)=>node && typeof node==='object' ? [node,...(Array.isArray(node)?node.flatMap(nodes):nodes(node.props?.children))] : [];
  form();
  // Resolve the loading state without a network request in this hook harness.
  state[1]=[{lab_id:1,nama_lab:'Lab'}]; state[2]=false;
  const add=nodes(form()).find(n=>n.type==='button' && n.props.children==='Tambah Jadwal');
  assert.ok(add, 'the form provides an add-entry control');
  add.props.onClick();
  const entry=(field,value,which)=>{
    const inputs=nodes(form()).filter(n=>n.props?.name===field);
    assert.equal(inputs.length,2);
    inputs[which].props.onChange({target:{name:field,value}});
  };
  for (const [field,value] of Object.entries({lab_id:'1',tanggal_pakai:'2099-11-05',jam_mulai:'08:00',jam_selesai:'09:00',kelas:'X',mata_pelajaran:'Komputer',kegiatan:'Belajar'})) { entry(field,value,0); entry(field,field==='kelas'?'XI':value,1); }
  entry('kelas','   ',1);
  await form().props.onSubmit({preventDefault(){}});
  assert.equal(posted.length,0);
  assert.match(form().props.error,/Jadwal 2/);
  entry('kelas','XI',1);
  await form().props.onSubmit({preventDefault(){}});
  assert.equal(posted.length,1);
  assert.equal(posted[0][0],'/pengajuan/create-bulk');
  assert.equal(posted[0][1].jadwal.length,2);
  assert.deepEqual(posted[0][1].jadwal.map(x=>x.kelas),['X','XI']);
  const remove=nodes(form()).find(n=>n.type==='button' && Array.isArray(n.props.children) && n.props.children.join('')==='Hapus Jadwal 1');
  assert.ok(remove);
  remove.props.onClick();
  const remaining=nodes(form()).filter(n=>n.props?.name==='kelas');
  assert.equal(remaining.length,1);
  assert.equal(remaining[0].props.value,'XI');
  await form().props.onSubmit({preventDefault(){}});
  assert.equal(posted[1][0],'/pengajuan/create');
  assert.equal(posted[1][1].kelas,'XI');
});
