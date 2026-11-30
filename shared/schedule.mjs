// weekly_schedule: null = legacy uniform timetable; otherwise exactly these five
// day keys, each an array of {type: 'lesson'|'break', start: 'HH:mm', end: 'HH:mm'}.
// Empty day = closed. Intervals are half-open, non-overlapping; adjacent lessons
// may be booked together. No automatic sample schedule or duration inference.
export function validateWeeklySchedule(value) {
  if (value == null) return '';
  if (typeof value !== 'object' || Array.isArray(value) || Object.keys(value).length !== DAYS.length || DAYS.some(day => !Array.isArray(value[day]))) return 'Jadwal harus memuat Senin–Jumat.';
  for (const day of DAYS) {
    let end = -1;
    for (const interval of [...value[day]].sort((a,b) => String(a?.start).localeCompare(String(b?.start)))) {
      if (!interval || !['lesson','break'].includes(interval.type) || Object.keys(interval).some(key => !['type','start','end'].includes(key)) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(interval.start) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(interval.end) || minutes(interval.end) <= minutes(interval.start)) return `${day}: interval pelajaran/istirahat tidak valid.`;
      if (minutes(interval.start) < end) return `${day}: interval pelajaran dan istirahat tidak boleh tumpang tindih.`;
      end = minutes(interval.end);
    }
  }
  return '';
}
export function scheduleDay(date) {
  if (date instanceof Date) return DAYS[date.getDay()-1];
  if (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return undefined;
  const parsed = new Date(`${date}T12:00:00Z`);
  return Number.isFinite(+parsed) && parsed.toISOString().slice(0,10) === date ? DAYS[parsed.getUTCDay()-1] : undefined;
}
export function validateScheduleTime(from, to, settings = {}, date) {
  if (settings.weekly_schedule != null) {
    const error = validateWeeklySchedule(settings.weekly_schedule);
    if (error) return error;
    const intervals = settings.weekly_schedule[scheduleDay(date)];
    const a = minutes(from), b = minutes(to);
    if (!intervals || !Number.isFinite(a) || !Number.isFinite(b) || b <= a) return 'Tanggal atau jam pengajuan tidak valid (Senin–Jumat).';
    let cursor = a;
    for (const interval of [...intervals].sort((x,y) => x.start.localeCompare(y.start))) {
      if (interval.type === 'lesson' && minutes(interval.start) === cursor && minutes(interval.end) <= b) cursor = minutes(interval.end);
      if (cursor === b) return '';
    }
    return 'Jam harus mengikuti pelajaran yang dikonfigurasi dan tidak boleh melewati istirahat atau waktu tidak tersedia.';
  }
  const start = minutes(settings.schedule_start || '07:00');
  const end = minutes(settings.schedule_end || '17:00');
  const a = minutes(from), b = minutes(to);
  if (!Number.isFinite(a) || !Number.isFinite(b) || b <= a) return 'Jam selesai harus setelah jam mulai dengan format HH:MM.';
  if (a < start || b > end) return 'Jam pengajuan harus berada dalam jam operasional sekolah.';
  const duration = Number(settings.lesson_duration ?? 60);
  if (duration > 0 && ((a-start) % duration !== 0 || (b !== end && (b-start) % duration !== 0))) return `Jam harus sesuai kelipatan ${duration} menit dari jam mulai sekolah.`;
  return '';
}
export const DAYS = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];
export const minutes = value => {
  const match = /^(\d{2}):([0-5]\d)(?::00)?$/.exec(String(value));
  return match && +match[1] < 24 ? +match[1] * 60 + +match[2] : NaN;
};
export const timeLabel = value => `${String(Math.floor(value / 60)).padStart(2, '0')}:${String(value % 60).padStart(2, '0')}`;
export function buildScheduleGrid(items, monday, settings = {}) {
  const start = minutes(settings.schedule_start || '07:00');
  const end = minutes(settings.schedule_end || '17:00');
  const duration = Number(settings.lesson_duration) || 60;
  const weekly = settings.weekly_schedule != null && !validateWeeklySchedule(settings.weekly_schedule) ? settings.weekly_schedule : null;
  const boundaries = new Set(weekly ? [] : [start, end]);
  if (weekly) for (const intervals of Object.values(weekly)) for (const interval of intervals) { boundaries.add(minutes(interval.start)); boundaries.add(minutes(interval.end)); }
  else for (let t = start; t < end; t += duration) boundaries.add(t);
  const weekEnd = new Date(`${monday}T12:00:00`);
  weekEnd.setDate(weekEnd.getDate() + 4);
  const relevant = items.filter(item => {
    const date = String(item.tanggal).slice(0, 10);
    return date >= monday && new Date(`${date}T12:00:00`) <= weekEnd;
  });
  for (const item of relevant) {
    for (const t of [minutes(item.jam_mulai), minutes(item.jam_selesai)]) {
      if (Number.isFinite(t)) boundaries.add(t);
    }
  }
  const points = [...boundaries].sort((a,b) => a-b);
  const slots = points.slice(0,-1).map(timeLabel);
  const grid = Object.fromEntries(DAYS.map(day => [day, Object.fromEntries(slots.map(slot => [slot,null]))]));
  if (weekly) for (const day of DAYS) for (const slot of slots) {
    const interval = weekly[day].find(item => minutes(item.start) <= minutes(slot) && minutes(item.end) > minutes(slot));
    if (!interval || interval.type === 'break') grid[day][slot] = {isUnavailable:true, isBreak:interval?.type === 'break'};
  }
  for (const item of relevant) {
    const day = DAYS[new Date(`${String(item.tanggal).slice(0,10)}T12:00:00`).getDay()-1];
    if (!day) continue;
    const indices = points.slice(0,-1).map((t,i) => t >= minutes(item.jam_mulai) && t < minutes(item.jam_selesai) ? i : -1).filter(i => i >= 0);
    indices.forEach((index,i) => { grid[day][slots[index]] = i === 0 ? {...item, isStartCell:true, rowspan:indices.length} : {isOccupiedByOther:true}; });
  }
  return { grid, slots };
}
