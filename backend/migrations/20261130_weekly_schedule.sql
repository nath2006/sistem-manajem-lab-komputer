-- Additive: NULL preserves the legacy uniform timetable; no sample data.
-- Shape and validation: shared/schedule.mjs (Senin..Jumat arrays).
ALTER TABLE school_settings ADD COLUMN weekly_schedule JSON NULL;
