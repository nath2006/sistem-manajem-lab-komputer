import { createSettingsService } from '../services/settingsService.js';

export function createSettingsController(db, options) {
  const service = createSettingsService(db, options);
  return {
    async get(req, res, next) {
      try { res.set('Cache-Control', 'no-store'); return res.json({ data: await service.get() }); }
      catch (error) { return next(error); }
    },
    async update(req, res, next) {
      try {
        if (req.is('multipart/form-data') && Object.hasOwn(req.body, 'weekly_schedule')) {
          try { req.body.weekly_schedule = JSON.parse(req.body.weekly_schedule); }
          catch { const error = new Error('Jadwal mingguan harus JSON valid.'); error.status = 400; throw error; }
        }
        return res.json({ data: await service.update(req.is('multipart/form-data') ? { ...req.body, lesson_duration: /^\d+$/.test(req.body.lesson_duration) ? Number(req.body.lesson_duration) : req.body.lesson_duration } : req.body, req.file), message: 'Pengaturan berhasil disimpan.' }); }
      catch (error) { return next(error); }
    },
  };
}
