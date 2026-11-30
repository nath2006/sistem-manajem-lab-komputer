import { DAYS } from '../../../../shared/schedule.mjs';
const field = 'rounded-md border border-gray-300 p-2 text-gray-900';
export default function WeeklyScheduleEditor({ value, onChange }) {
  const update = (day, intervals) => onChange({ ...value, [day]: intervals });
  return <section className="space-y-4" aria-label="Jadwal mingguan">
    <label className="flex items-center gap-2"><input type="checkbox" checked={value != null} onChange={event => onChange(event.target.checked ? Object.fromEntries(DAYS.map(day => [day, []])) : null)} />Atur pelajaran dan istirahat per hari</label>
    <p className="text-sm text-gray-600">{value == null ? 'Menggunakan jam dan durasi seragam di atas.' : 'Hari tanpa interval tidak tersedia. Jam mulai dan selesai bebas diubah; interval tidak boleh tumpang tindih. Istirahat tidak dapat dipesan.'}</p>
    {value != null && DAYS.map(day => <fieldset key={day} className="rounded-md border border-gray-200 p-3 space-y-3">
      <legend className="font-semibold px-1">{day}</legend>
      {value[day].map((interval, index) => <div key={index} className="flex flex-wrap items-end gap-3">
        <label>Jenis<select className={`${field} block`} value={interval.type} onChange={event => update(day, value[day].map((row,i) => i === index ? {...row,type:event.target.value} : row))}><option value="lesson">Pelajaran</option><option value="break">Istirahat (tidak tersedia)</option></select></label>
        {['start','end'].map(key => <label key={key}>{key === 'start' ? 'Mulai' : 'Selesai'}<input aria-label={`${day} ${index+1} ${key === 'start' ? 'mulai' : 'selesai'}`} type="time" required step="60" className={`${field} block`} value={interval[key]} onChange={event => update(day, value[day].map((row,i) => i === index ? {...row,[key]:event.target.value} : row))} /></label>)}
        <button type="button" className="p-2 text-red-700 underline" aria-label={`Hapus interval ${index+1} ${day}`} onClick={() => update(day,value[day].filter((_,i) => i !== index))}>Hapus</button>
      </div>)}
      <button type="button" className="rounded-md px-3 py-2 text-maroon bg-maroon/10 hover:bg-maroon/20" onClick={() => update(day,[...value[day],{type:'lesson',start:'',end:''}])}>Tambah interval {day}</button>
    </fieldset>)}
  </section>;
}
