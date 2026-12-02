import test from 'node:test';
import assert from 'node:assert/strict';
import {buildSettingsRequest} from '../../frontend/src/features/Pengaturan/settingsLogo.mjs';
import {renderUI} from './helpers/renderUI.js';
test('logo multipart keeps weekly schedule as JSON including explicit null',()=>{
 for(const weekly_schedule of [null,{Senin:[],Selasa:[],Rabu:[],Kamis:[],Jumat:[]}]) {
 const {data}=buildSettingsRequest({weekly_schedule},new Blob(['logo']));
 assert.equal(data.get('weekly_schedule'),JSON.stringify(weekly_schedule));
 }
});
test('weekly editor supports add, edit and remove independently per day',async()=>{
 const result=await renderUI(`import React from 'react';import{act,create}from'react-test-renderer';import Editor from './src/features/Pengaturan/WeeklyScheduleEditor';globalThis.IS_REACT_ACT_ENVIRONMENT=true;module.exports=(async()=>{let value=null,root;function App(){const[v,set]=React.useState(null);value=v;return <Editor value={v} onChange={set}/>};await act(async()=>{root=create(<App/>)});await act(async()=>root.root.findByType('input').props.onChange({target:{checked:true}}));const add=()=>root.root.findAllByType('button').find(b=>b.props.children.join?.('')==='Tambah interval Senin');await act(async()=>add().props.onClick());await act(async()=>root.root.findAllByType('input').find(x=>x.props.type==='time').props.onChange({target:{value:'10:30'}}));const snapshot=JSON.parse(JSON.stringify(value));await act(async()=>root.root.findAllByType('button').find(b=>b.props['aria-label']==='Hapus interval 1 Senin').props.onClick());const removed=value.Senin.length;await act(async()=>root.unmount());return {snapshot,removed}})();`);
 assert.equal(result.snapshot.Senin[0].start,'10:30');assert.deepEqual(result.snapshot.Selasa,[]);assert.equal(result.removed,0);
});
test('unsaved preview displays manual numbers, blank times and validation',async()=>{
 const html=await renderUI(`import React from 'react';import{renderToStaticMarkup}from'react-dom/server';import Editor from './src/features/Pengaturan/WeeklyScheduleEditor';module.exports=renderToStaticMarkup(<Editor value={{Senin:[{type:'lesson',start:'',end:'13:25',lesson_number:7}],Selasa:[],Rabu:[],Kamis:[],Jumat:[]}} onChange={()=>{}}/>);`);
 assert.match(html,/Pratinjau belum disimpan/);assert.match(html,/<table/);assert.match(html,/- - 13:25/);assert.match(html,/Jam Pelajaran Ke/);assert.match(html,/role="alert"/);
});
test('bulk copy selects explicit targets and clones rows without Friday or source mutation',async()=>{
 const result=await renderUI(`import React from 'react';import{act,create}from'react-test-renderer';import Editor from './src/features/Pengaturan/WeeklyScheduleEditor';globalThis.IS_REACT_ACT_ENVIRONMENT=true;module.exports=(async()=>{let value,root;const initial={Senin:[{type:'lesson',start:'12:45',end:'13:25',lesson_number:7}],Selasa:[],Rabu:[],Kamis:[],Jumat:[]};function App(){const[v,set]=React.useState(initial);value=v;return <Editor value={v} onChange={set}/>};await act(async()=>{root=create(<App/>)});for(const day of ['Selasa','Rabu','Kamis'])await act(async()=>root.root.findByProps({'aria-label':'Salin ke '+day}).props.onChange({target:{checked:true}}));await act(async()=>root.root.findByProps({'aria-label':'Terapkan salinan jadwal'}).props.onClick());const result={value,independent:value.Senin!==value.Selasa&&value.Senin[0]!==value.Selasa[0]&&value.Selasa[0]!==value.Rabu[0],source:initial.Senin===value.Senin};await act(async()=>root.unmount());return result})();`);
 assert.equal(result.independent,true);assert.equal(result.source,true);assert.deepEqual(result.value.Jumat,[]);assert.equal(result.value.Kamis[0].lesson_number,7);
});
test('bulk replacement confirms cancel and accept while preserving Friday',async()=>{
 const result=await renderUI(`import React from 'react';import{act,create}from'react-test-renderer';import Editor from './src/features/Pengaturan/WeeklyScheduleEditor';globalThis.IS_REACT_ACT_ENVIRONMENT=true;module.exports=(async()=>{let value,root,calls=0;const initial=Object.fromEntries(['Senin','Selasa','Rabu','Kamis','Jumat'].map((day,i)=>[day,[{type:'lesson',start:'07:00',end:'07:45',lesson_number:i+1}]]));function App(){const[v,set]=React.useState(initial);value=v;return <Editor value={v} onChange={set}/>};await act(async()=>{root=create(<App/>)});await act(async()=>root.root.findByProps({'aria-label':'Salin ke Selasa'}).props.onChange({target:{checked:true}}));globalThis.window={confirm:()=>{calls++;return false}};await act(async()=>root.root.findByProps({'aria-label':'Terapkan salinan jadwal'}).props.onClick());const pending=value===initial;await act(async()=>root.root.findAllByType('button').find(x=>x.props.children==='Batal').props.onClick());const cancelled=pending&&value===initial;await act(async()=>root.root.findByProps({'aria-label':'Terapkan salinan jadwal'}).props.onClick());await act(async()=>root.root.findAllByType('button').find(x=>x.props.children==='Ganti jadwal').props.onClick());const result={cancelled,calls,number:value.Selasa[0].lesson_number,friday:value.Jumat===initial.Jumat,independent:value.Selasa[0]!==value.Senin[0]};await act(async()=>root.unmount());delete globalThis.window;return result})();`);
 assert.deepEqual(result,{cancelled:true,calls:0,number:1,friday:true,independent:true});
});
test('weekly editor renders five editable days and unavailable break labels',async()=>{
 const html=await renderUI(`import React from 'react';import{renderToStaticMarkup}from'react-dom/server';import WeeklyScheduleEditor from './src/features/Pengaturan/WeeklyScheduleEditor';module.exports=renderToStaticMarkup(<WeeklyScheduleEditor value={{Senin:[{type:'break',start:'09:15',end:'09:45'}],Selasa:[],Rabu:[],Kamis:[],Jumat:[]}} onChange={()=>{}}/>);`);
 for(const day of ['Senin','Selasa','Rabu','Kamis','Jumat'])assert.ok(html.includes(day));
 assert.ok(html.includes('09:15'));assert.ok(html.includes('Istirahat (tidak tersedia)'));assert.ok(html.includes('Tambah interval'));assert.ok(html.includes('Hapus'));
});
