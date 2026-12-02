import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {renderUI} from './helpers/renderUI.js';

test('approval caller uses the shared confirmation rather than a separate SweetAlert prompt',()=>{const source=readFileSync(new URL('../../frontend/src/features/KelolaJadwalLab/PengajuanJadwalLab.jsx',import.meta.url),'utf8');assert.match(source,/<ConfirmationModal/);assert.doesNotMatch(source,/showCancelButton/);});

test('confirmation blocks duplicate accepts and dismissal while pending, and recovers from failure', async () => {
 const result=await renderUI(`import React from 'react';import{act,create}from'react-test-renderer';import Confirm from './src/Components/DetailModal/ConfirmationModal';globalThis.IS_REACT_ACT_ENVIRONMENT=true;module.exports=(async()=>{let root,calls=0,closed=0,reject;await act(async()=>{root=create(<Confirm title="Confirmer" onClose={()=>closed++} onConfirm={()=>{calls++;return new Promise((_,r)=>reject=r)}}/>)});const buttons=()=>root.root.findAllByType('button');const accept=buttons().find(x=>x.props.children==='Lanjutkan');await act(async()=>{accept.props.onClick();accept.props.onClick()});await act(async()=>buttons().find(x=>x.props.children==='Batal').props.onClick());const busy={calls,closed,disabled:buttons().every(x=>x.props.disabled)};await act(async()=>reject(new Error('failure')));const alert=root.root.findByProps({role:'alert'}).props.children;await act(async()=>buttons().find(x=>x.props.children==='Batal').props.onClick());await act(async()=>root.unmount());return {busy,alert,closed}})();`);
 assert.deepEqual(result.busy,{calls:1,closed:0,disabled:true});assert.match(result.alert,/belum berhasil/);assert.equal(result.closed,1);
});

test('rejection submission is single-flight even before parent busy state commits', async () => {
 const result=await renderUI(`import React from 'react';import{act,create}from'react-test-renderer';import Reject from './src/Components/KelolaJadwalLab/RejectModal';globalThis.IS_REACT_ACT_ENVIRONMENT=true;module.exports=(async()=>{let root,calls=0,resolve;await act(async()=>{root=create(<Reject requestData={{pengajuan_id:1}} onClose={()=>{}} onSubmit={()=>{calls++;return new Promise(r=>resolve=r)}}/>)});await act(async()=>root.root.findByType('textarea').props.onChange({target:{value:'Jadwal bentrok'}}));const submit=root.root.findByType('form').props.onSubmit;await act(async()=>{submit({preventDefault(){}});submit({preventDefault(){}})});await act(async()=>resolve());await act(async()=>root.unmount());return calls})();`);
 assert.equal(result,1);
});
