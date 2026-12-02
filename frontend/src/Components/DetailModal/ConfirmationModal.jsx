import { useRef, useState } from 'react';
import ModalContainer from './ModalContainer';

export default function ConfirmationModal({ title, children, onClose, onConfirm, confirmLabel = 'Lanjutkan', destructive = false, isBusy = false }) {
  const lock = useRef(false);
  const [pending, setPending] = useState(false);
  const [error, setError] = useState('');
  const busy = pending || isBusy;
  const close = () => { if (!lock.current && !isBusy) onClose(); };
  const confirm = async () => {
    if (lock.current || isBusy) return;
    lock.current = true;
    setPending(true);
    setError('');
    try { await onConfirm(); }
    catch { setError('Tindakan belum berhasil. Silakan coba lagi.'); }
    finally { lock.current = false; setPending(false); }
  };
  const button = 'min-h-11 w-full rounded-lg px-4 py-2.5 text-sm font-semibold focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-maroon focus-visible:ring-offset-2 disabled:cursor-not-allowed disabled:opacity-50';
  return <ModalContainer title={title} onClose={close} isBusy={busy} compact
    primaryButton={<button type="button" disabled={busy} onClick={confirm} className={`${button} bg-maroon text-white hover:bg-maroon/90`}>{busy ? 'Memproses...' : confirmLabel}</button>}
    secondaryButton={<button type="button" disabled={busy} onClick={close} className={`${button} border border-gray-300 bg-white text-gray-700 hover:bg-gray-50`}>Batal</button>}>
    <div aria-busy={busy} className="space-y-4 text-sm leading-relaxed text-gray-600">
      {destructive && <p className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 font-medium text-red-800">Periksa sebelum melanjutkan</p>}
      {children}
      {error && <p role="alert" className="text-red-700">{error}</p>}
    </div>
  </ModalContainer>;
}
