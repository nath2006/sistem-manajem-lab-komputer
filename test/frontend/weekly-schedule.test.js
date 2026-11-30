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
 const result=await renderUI(`import React from 'react';import{act,create}from'react-test-renderer';import Editor from './src/features/Pengaturan/WeeklyScheduleEditor';globalThis.IS_REACT_ACT_ENVIRONMENT=true;module.exports=(async()=>{let value=null,root;function App(){const[v,set]=React.useState(null);value=v;return <Editor value={v} onChange={set}/>};await act(async()=>{root=create(<App/>)});await act(async()=>root.root.findByType('input').props.onChange({target:{checked:true}}));const add=()=>root.root.findAllByType('button').find(b=>b.props.children.join?.('')==='Tambah interval Senin');await act(async()=>add().props.onClick());await act(async()=>root.root.findAllByType('input').find(x=>x.props.type==='time').props.onChange({target:{value:'10:30'}}));const snapshot=JSON.parse(JSON.stringify(value));await act(async()=>root.root.findAllByType('button').find(b=>b.props.children==='Hapus').props.onClick());const removed=value.Senin.length;await act(async()=>root.unmount());return {snapshot,removed}})();`);
 assert.equal(result.snapshot.Senin[0].start,'10:30');assert.deepEqual(result.snapshot.Selasa,[]);assert.equal(result.removed,0);
});
test('weekly editor renders five editable days and unavailable break labels',async()=>{
 const html=await renderUI(`import React from 'react';import{renderToStaticMarkup}from'react-dom/server';import WeeklyScheduleEditor from './src/features/Pengaturan/WeeklyScheduleEditor';module.exports=renderToStaticMarkup(<WeeklyScheduleEditor value={{Senin:[{type:'break',start:'09:15',end:'09:45'}],Selasa:[],Rabu:[],Kamis:[],Jumat:[]}} onChange={()=>{}}/>);`);
 for(const day of ['Senin','Selasa','Rabu','Kamis','Jumat'])assert.ok(html.includes(day));
 assert.ok(html.includes('09:15'));assert.ok(html.includes('Istirahat (tidak tersedia)'));assert.ok(html.includes('Tambah interval'));assert.ok(html.includes('Hapus'));
});
