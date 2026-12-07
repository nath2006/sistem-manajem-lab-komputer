import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const root = fileURLToPath(new URL('../../', import.meta.url));

test('schedule status badges show Menunggu for both pending statuses', async () => {
  const result = await build({
    entryPoints: [fileURLToPath(new URL('../../frontend/src/Components/KelolaJadwalLab/PengecekanStatus.jsx', import.meta.url))],
    absWorkingDir: root, bundle: true, platform: 'node', format: 'cjs', write: false,
    external: ['react', 'react/jsx-runtime'], define: { 'import.meta.env': '{}' },
    plugins: [{ name: 'boundaries', setup(b) {
      b.onResolve({ filter: /(?:Loading\/Skeleton|Layouts\/(?:Dashboard|Table)|utils\/(?:api|useTitle)|Context\/AuthContext|Notification\/Notif)$/ }, args => ({ path: args.path, namespace: 'fixture' }));
      b.onLoad({ filter: /.*/, namespace: 'fixture' }, ({ path }) => ({ loader: 'jsx', contents:
        path.endsWith('AuthContext') ? `import React from 'react'; export const AuthContext=React.createContext({state:{userId:1,isAuthenticated:true,isLoading:false}});` :
        path.endsWith('/api') ? `export async function get(path){globalThis.__statusCalls.push(path);return ['menunggu','pending','MENUNGGU','disetujui','ditolak'].map((status,i)=>({pengajuan_id:i,status}));}` :
        path.endsWith('useTitle') ? `export default ()=>{};` :
        path.endsWith('Skeleton') ? `export const SkeletonRows=()=>null;` :
        path.endsWith('/Table') ? `import React from 'react';export default ({data,renderRow})=><table><tbody>{data.map(renderRow)}</tbody></table>;` :
        `import React from 'react';export default ({children})=><main>{children}</main>;`
      }));
    }}]
  });
  const module = { exports: {} };
  new Function('require', 'module', 'exports', result.outputFiles[0].text)(require, module, module.exports);
  globalThis.__statusCalls = [];
  globalThis.IS_REACT_ACT_ENVIRONMENT = true;
  const React = require('react');
  const { create, act } = require('react-test-renderer');
  let renderer;
  try {
    await act(async () => { renderer = create(React.createElement(module.exports.default)); });
    assert.deepEqual(globalThis.__statusCalls, ['/pengajuan/status']);
    const badges = renderer.root.findAll(node => node.type === 'span' && node.props.className?.includes('rounded-full'));
    assert.deepEqual(badges.map(b => b.props.children), ['Menunggu', 'Menunggu', 'Menunggu', 'disetujui', 'ditolak']);
    assert.ok(badges.slice(0, 3).every(b => b.props.className.includes('bg-yellow-100')));
  } finally {
    if (renderer) await act(async () => renderer.unmount());
    delete globalThis.__statusCalls;
  }
});
