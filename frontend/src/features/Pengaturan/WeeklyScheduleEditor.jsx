import { useState } from "react";
import ConfirmationModal from "../../Components/DetailModal/ConfirmationModal";
import { Trash2 } from "lucide-react";
import {
  DAYS,
  validateWeeklySchedule,
  buildScheduleGrid,
  generateScheduleDraft,
} from "../../../../shared/schedule.mjs";
const field = "rounded-md border border-gray-300 p-2 text-gray-900";
export default function WeeklyScheduleEditor({ value, onChange }) {
  const [mode, setMode] = useState("manual");
  const [confirmation, setConfirmation] = useState(null);
  const [generation, setGeneration] = useState({
    days: [],
    start: "07:00",
    end: "09:00",
    duration: 30,
    breaks: [],
  });
  const [generationError, setGenerationError] = useState("");
  const generate = () => {
    const result = generateScheduleDraft(value, generation);
    setGenerationError(result.error);
    if (result.error) return;
    const apply = () => {
      onChange(result.value);
      setMode("manual");
      setEditingDay(generation.days[0]);
      setConfirmation(null);
    };
    if (generation.days.some((day) => value[day].length))
      setConfirmation({
        message: `Ganti jadwal ${generation.days.join(", ")} dengan pola otomatis? Hari lain tidak berubah.`,
        apply,
      });
    else apply();
  };
  const [editingDay, setEditingDay] = useState("Senin");
  const [source, setSource] = useState("Senin");
  const [targets, setTargets] = useState([]);
  const error = validateWeeklySchedule(value);
  const preview =
    value && !error
      ? buildScheduleGrid([], "2026-11-30", { weekly_schedule: value })
      : null;
  const copy = () => {
    const selected = targets.filter((day) => day !== source);
    const next = {
      ...value,
      ...Object.fromEntries(
        selected.map((day) => [day, value[source].map((row) => ({ ...row }))]),
      ),
    };
    const apply = () => {
      onChange(next);
      setConfirmation(null);
    };
    if (selected.some((day) => value[day].length))
      setConfirmation({
        message: `Ganti jadwal ${selected.join(", ")} dengan jadwal ${source}? Hari lain tidak berubah.`,
        apply,
      });
    else apply();
  };
  const update = (day, intervals) => onChange({ ...value, [day]: intervals });
  return (
    <section
      className="schedule-editor min-w-0 max-w-full space-y-4"
      aria-label="Jadwal mingguan"
    >
      {confirmation && (
        <ConfirmationModal
          title="Ganti jadwal terpilih?"
          confirmLabel="Ganti jadwal"
          destructive
          onClose={() => setConfirmation(null)}
          onConfirm={confirmation.apply}
        >
          <p>{confirmation.message}</p>
          <p>
            Interval lama pada hari terpilih akan diganti. Perubahan hanya
            menjadi draf sampai Anda menyimpan pengaturan.
          </p>
        </ConfirmationModal>
      )}
      <label className="flex items-center gap-2">
        <input
          type="checkbox"
          checked={value != null}
          onChange={(event) =>
            onChange(
              event.target.checked
                ? Object.fromEntries(DAYS.map((day) => [day, []]))
                : null,
            )
          }
        />
        Atur pelajaran dan istirahat per hari
      </label>
      <p className="text-sm text-gray-600">
        {value == null
          ? "Menggunakan jam dan durasi seragam di atas."
          : "Hari tanpa interval tidak tersedia. Jam mulai dan selesai bebas diubah; interval tidak boleh tumpang tindih. Istirahat tidak dapat dipesan."}
      </p>
      {value != null && (
        <>
          <div
            className="flex flex-wrap items-center gap-2"
            role="group"
            aria-label="Mode penyusunan jadwal"
          >
            {["manual", "otomatis"].map((item) => (
              <button
                key={item}
                type="button"
                aria-pressed={mode === item}
                onClick={() => setMode(item)}
                className={`min-h-11 rounded-md border px-4 py-2 text-sm font-medium focus-visible:ring-2 focus-visible:ring-maroon ${mode === item ? "border-maroon bg-maroon text-white hover:bg-maroon/90" : "border-gray-300 bg-white text-gray-700 hover:bg-gray-50"}`}
              >
                {item === "manual" ? "Manual" : "Otomatis"}
              </button>
            ))}
          </div>
          <p className="text-sm text-gray-600">
            Draf belum disimpan. Buat pola otomatis atau sunting interval
            manual, lalu tekan Simpan Pengaturan.
          </p>
          {generationError && (
            <p
              role="alert"
              className="rounded-md border border-red-200 bg-red-50 p-3 text-sm text-red-800"
            >
              {generationError}
            </p>
          )}
          {mode === "otomatis" && (
            <fieldset className="space-y-4 rounded-lg border border-gray-200 bg-gray-50 p-4">
              <legend className="px-1 font-semibold text-gray-900">
                Buat pola pelajaran
              </legend>
              <div className="flex flex-wrap gap-2">
                {DAYS.map((day) => (
                  <label
                    key={day}
                    className="flex min-h-11 items-center gap-2 rounded-md border border-gray-300 bg-white px-3 text-sm"
                  >
                    <input
                      type="checkbox"
                      aria-label={`Buat untuk ${day}`}
                      checked={generation.days.includes(day)}
                      onChange={(event) =>
                        setGeneration({
                          ...generation,
                          days: event.target.checked
                            ? [...generation.days, day]
                            : generation.days.filter((item) => item !== day),
                        })
                      }
                    />
                    {day}
                  </label>
                ))}
              </div>
              <div className="flex flex-wrap gap-3">
                {["start", "end"].map((key) => (
                  <label key={key} className="text-sm text-gray-700">
                    {key === "start" ? "Jam buka" : "Jam tutup"}
                    <input
                      type="time"
                      aria-label={
                        key === "start"
                          ? "Jam buka otomatis"
                          : "Jam tutup otomatis"
                      }
                      className={`${field} block`}
                      value={generation[key]}
                      onChange={(event) =>
                        setGeneration({
                          ...generation,
                          [key]: event.target.value,
                        })
                      }
                    />
                  </label>
                ))}
                <label className="text-sm text-gray-700">
                  Durasi pelajaran (menit)
                  <input
                    type="number"
                    min="1"
                    step="1"
                    aria-label="Durasi otomatis"
                    className={`${field} block w-40`}
                    value={generation.duration}
                    onChange={(event) =>
                      setGeneration({
                        ...generation,
                        duration: Number(event.target.value),
                      })
                    }
                  />
                </label>
              </div>
              <div className="space-y-2">
                <h4 className="text-sm font-semibold text-gray-800">
                  Durasi per blok waktu (opsional)
                </h4>
                <p className="text-sm text-gray-600">
                  Tanpa blok tambahan, gunakan durasi di atas. Untuk pagi 45
                  menit dan sore 40 menit, isi blok berurutan dari jam buka
                  sampai jam tutup. Pola 40/35/45 menit dapat dibuat sebagai
                  tiga blok atau disunting manual.
                </p>
                {(generation.blocks || []).map((block, index) => (
                  <div key={index} className="flex flex-wrap items-end gap-3">
                    {["start", "end", "duration"].map((key) => (
                      <label key={key} className="text-sm text-gray-700">
                        {key === "start"
                          ? "Mulai blok"
                          : key === "end"
                            ? "Selesai blok"
                            : "Menit / pelajaran"}
                        <input
                          aria-label={`Blok ${index + 1} ${key}`}
                          type={key === "duration" ? "number" : "time"}
                          min={key === "duration" ? 1 : undefined}
                          className={`${field} block w-36`}
                          value={block[key]}
                          onChange={(event) =>
                            setGeneration({
                              ...generation,
                              blocks: generation.blocks.map((row, i) =>
                                i === index
                                  ? {
                                      ...row,
                                      [key]:
                                        key === "duration"
                                          ? Number(event.target.value)
                                          : event.target.value,
                                    }
                                  : row,
                              ),
                            })
                          }
                        />
                      </label>
                    ))}
                    <button
                      type="button"
                      className="min-h-11 px-3 text-sm text-red-700 hover:bg-red-50"
                      onClick={() => {
                        const blocks = generation.blocks.filter(
                          (_, i) => i !== index,
                        );
                        setGeneration({
                          ...generation,
                          blocks: blocks.length ? blocks : undefined,
                        });
                      }}
                    >
                      Hapus blok {index + 1}
                    </button>
                  </div>
                ))}
                <button
                  type="button"
                  className="min-h-11 rounded-md border border-gray-300 bg-white px-3 text-sm hover:bg-gray-50"
                  onClick={() =>
                    setGeneration({
                      ...generation,
                      blocks: [
                        ...(generation.blocks || []),
                        {
                          start:
                            generation.blocks?.at(-1)?.end || generation.start,
                          end: generation.end,
                          duration: generation.duration,
                        },
                      ],
                    })
                  }
                >
                  Tambah blok waktu
                </button>
              </div>
              <div className="space-y-2">
                <h4 className="text-sm font-semibold text-gray-800">
                  Istirahat
                </h4>
                {generation.breaks.map((pause, index) => (
                  <div key={index} className="flex flex-wrap items-end gap-3">
                    {["start", "end"].map((key) => (
                      <label key={key} className="text-sm text-gray-700">
                        {key === "start" ? "Mulai" : "Selesai"}
                        <input
                          type="time"
                          aria-label={`Istirahat ${index + 1} ${key}`}
                          className={`${field} block`}
                          value={pause[key]}
                          onChange={(event) =>
                            setGeneration({
                              ...generation,
                              breaks: generation.breaks.map((row, i) =>
                                i === index
                                  ? { ...row, [key]: event.target.value }
                                  : row,
                              ),
                            })
                          }
                        />
                      </label>
                    ))}
                    <button
                      type="button"
                      className="min-h-11 px-3 text-sm text-red-700 hover:bg-red-50 rounded-md"
                      onClick={() =>
                        setGeneration({
                          ...generation,
                          breaks: generation.breaks.filter(
                            (_, i) => i !== index,
                          ),
                        })
                      }
                    >
                      Hapus istirahat {index + 1}
                    </button>
                  </div>
                ))}
                <button
                  type="button"
                  className="min-h-11 rounded-md border border-gray-300 bg-white px-3 text-sm text-gray-700 hover:bg-gray-50"
                  onClick={() =>
                    setGeneration({
                      ...generation,
                      breaks: [...generation.breaks, { start: "", end: "" }],
                    })
                  }
                >
                  Tambah istirahat
                </button>
              </div>
              <p className="text-sm text-gray-600">
                Durasi harus tepat hingga istirahat dan jam tutup. Waktu tidak
                akan dipotong atau digeser. Untuk pengecualian Jumat, pilih
                Jumat saja lalu buat ulang.
              </p>
              <button
                type="button"
                aria-label="Buat draf otomatis"
                onClick={generate}
                className="min-h-11 rounded-md bg-maroon px-4 py-2 text-sm font-medium text-white hover:bg-maroon/90 focus-visible:ring-2 focus-visible:ring-maroon"
              >
                Buat draf otomatis
              </button>
            </fieldset>
          )}
        </>
      )}
      {value != null && mode === "manual" && (
        <details className="rounded-md border border-gray-200 p-3">
          <summary className="cursor-pointer text-sm font-medium text-gray-700">
            Salin jadwal antarhari
          </summary>
          <div className="mt-3 flex flex-wrap items-center gap-3">
            <label>
              Hari sumber{" "}
              <select
                className={field}
                value={source}
                onChange={(event) => {
                  setSource(event.target.value);
                  setTargets([]);
                }}
              >
                {DAYS.map((day) => (
                  <option key={day}>{day}</option>
                ))}
              </select>
            </label>
            <div className="flex flex-wrap gap-3">
              {DAYS.filter((day) => day !== source).map((day) => (
                <label key={day} className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    aria-label={`Salin ke ${day}`}
                    checked={targets.includes(day)}
                    onChange={(event) =>
                      setTargets((previous) =>
                        event.target.checked
                          ? [...previous, day]
                          : previous.filter((item) => item !== day),
                      )
                    }
                  />
                  {day}
                </label>
              ))}
            </div>
            <button
              type="button"
              aria-label="Terapkan salinan jadwal"
              disabled={!targets.length}
              onClick={copy}
              className="rounded-md px-3 py-2 text-maroon bg-maroon/10 hover:bg-maroon/20 disabled:opacity-50"
            >
              Terapkan ke hari terpilih
            </button>
          </div>
        </details>
      )}
      {value != null && mode === "manual" && (
        <div
          className="flex flex-wrap gap-1"
          role="group"
          aria-label="Hari yang disunting"
        >
          {DAYS.map((day) => (
            <button
              type="button"
              key={day}
              aria-pressed={editingDay === day}
              onClick={() => setEditingDay(day)}
              className={`min-h-11 rounded-md px-4 text-sm font-medium ${editingDay === day ? "bg-maroon text-white hover:bg-maroon/90" : "text-gray-700 hover:bg-gray-100"}`}
            >
              {day}
            </button>
          ))}
        </div>
      )}
      {value != null &&
        mode === "manual" &&
        [editingDay].map((day) => (
          <fieldset
            key={day}
            className="manual-period-editor rounded-md border border-gray-200 p-3 space-y-3"
          >
            <legend className="font-semibold px-1">{day}</legend>
            <div
              className="overflow-x-auto"
              tabIndex={0}
              role="region"
              aria-label={`Editor interval ${day}`}
            >
              <div className="period-head" aria-hidden="true">
                <span>Jenis</span>
                <span>Jam ke</span>
                <span>Mulai</span>
                <span>Selesai</span>
                <span>Aksi</span>
              </div>
              {value[day].map((interval, index) => (
                <div key={index} className="period-row">
                  <label>
                    Jenis
                    <select
                      className={`${field} block`}
                      value={interval.type}
                      onChange={(event) =>
                        update(
                          day,
                          value[day].map((row, i) => {
                            if (i !== index) return row;
                            const next = { ...row, type: event.target.value };
                            if (next.type === "break")
                              delete next.lesson_number;
                            return next;
                          }),
                        )
                      }
                    >
                      <option value="lesson">Pelajaran</option>
                      <option value="break">Istirahat (tidak tersedia)</option>
                    </select>
                  </label>
                  {interval.type === "lesson" && (
                    <label>
                      Jam Pelajaran Ke
                      <input
                        aria-label={`${day} ${index + 1} nomor pelajaran`}
                        type="number"
                        min="1"
                        step="1"
                        className={`${field} block w-36`}
                        value={interval.lesson_number ?? ""}
                        onChange={(event) =>
                          update(
                            day,
                            value[day].map((row, i) => {
                              if (i !== index) return row;
                              const next = { ...row };
                              if (event.target.value === "")
                                delete next.lesson_number;
                              else
                                next.lesson_number = Number(event.target.value);
                              return next;
                            }),
                          )
                        }
                      />
                    </label>
                  )}
                  {interval.type === "break" && (
                    <span className="text-center text-sm text-gray-500">—</span>
                  )}
                  {["start", "end"].map((key) => (
                    <label key={key}>
                      {key === "start" ? "Mulai" : "Selesai"}
                      <input
                        aria-label={`${day} ${index + 1} ${key === "start" ? "mulai" : "selesai"}`}
                        type="time"
                        required
                        step="60"
                        className={`${field} block`}
                        value={interval[key]}
                        onChange={(event) =>
                          update(
                            day,
                            value[day].map((row, i) =>
                              i === index
                                ? { ...row, [key]: event.target.value }
                                : row,
                            ),
                          )
                        }
                      />
                    </label>
                  ))}
                  <button
                    type="button"
                    title={`Hapus interval ${index + 1} ${day}`}
                    className="flex items-center justify-center rounded-md text-red-700 hover:bg-red-50 focus-visible:ring-2 focus-visible:ring-maroon"
                    aria-label={`Hapus interval ${index + 1} ${day}`}
                    onClick={() =>
                      update(
                        day,
                        value[day].filter((_, i) => i !== index),
                      )
                    }
                  >
                    <Trash2 size={16} aria-hidden="true" />
                  </button>
                </div>
              ))}
            </div>
            <button
              type="button"
              className="rounded-md px-3 py-2 text-maroon bg-maroon/10 hover:bg-maroon/20"
              onClick={() =>
                update(day, [
                  ...value[day],
                  { type: "lesson", start: "", end: "" },
                ])
              }
            >
              Tambah interval {day}
            </button>
          </fieldset>
        ))}
      {value != null && (
        <section aria-label="Pratinjau jadwal" className="space-y-2">
          <h3 className="font-semibold">Pratinjau belum disimpan</h3>
          {error && (
            <p role="alert" className="text-sm text-red-700">
              {error}
            </p>
          )}
          <p className="schedule-scroll-hint">
            Geser tabel untuk melihat semua hari ↔
          </p>
          <div
            className="schedule-table table-scroll-region bg-white rounded-lg shadow"
            role="region"
            aria-label="Pratinjau mingguan, geser untuk melihat semua hari"
            tabIndex={0}
          >
            <table className="min-w-full w-full border-collapse border border-gray-300 text-sm text-center text-gray-700">
              <thead>
                <tr className="bg-gray-100">
                  {["Waktu", "Jam Pelajaran Ke", ...DAYS].map(
                    (label, index) => (
                      <th
                        className={`border border-gray-300 text-center text-sm font-semibold text-gray-700 ${index < 2 ? "p-2 bg-maroon/10" : "p-3 min-w-[150px] sm:min-w-[180px] md:min-w-[200px]"}`}
                        key={label}
                      >
                        {label}
                      </th>
                    ),
                  )}
                </tr>
              </thead>
              <tbody>
                {preview
                  ? preview.slots.map((slot, i) => (
                      <tr key={slot}>
                        <td className="border border-gray-300 p-2 whitespace-nowrap bg-green-50">
                          {preview.rows[i].time}
                        </td>
                        <td
                          className={`border border-gray-300 p-2 ${preview.rows[i].isBreak ? "bg-red-100" : ""}`}
                        >
                          {preview.rows[i].lessonNumber}
                        </td>
                        {DAYS.map((day) => (
                          <td
                            key={day}
                            className={`border border-gray-300 p-2 text-xs ${preview.grid[day][slot]?.isBreak ? "bg-red-100 text-red-800" : preview.grid[day][slot]?.isUnavailable ? "bg-gray-100 text-gray-600" : "text-gray-600"}`}
                          >
                            {preview.rows[i].dayPeriods[day] && (
                              <span className="block mb-1 font-medium text-gray-700">
                                {preview.rows[i].dayPeriods[day]}
                              </span>
                            )}
                            {preview.grid[day][slot]?.isBreak
                              ? "Istirahat (tidak tersedia)"
                              : preview.grid[day][slot]?.isUnavailable
                                ? "Tidak tersedia"
                                : "Tersedia"}
                          </td>
                        ))}
                      </tr>
                    ))
                  : DAYS.flatMap((day) =>
                      value[day].map((row, i) => (
                        <tr key={`${day}-${i}`}>
                          <td className="border border-gray-300 p-2">{`${row.start || "-"} - ${row.end || "-"}`}</td>
                          <td className="border border-gray-300 p-2">
                            {row.type === "lesson"
                              ? (row.lesson_number ?? "-")
                              : "-"}
                          </td>
                          {DAYS.map((column) => (
                            <td
                              key={column}
                              className="border border-gray-300 p-2"
                            >
                              {column === day
                                ? row.type === "break"
                                  ? "Istirahat (tidak tersedia)"
                                  : "Draf belum valid"
                                : "-"}
                            </td>
                          ))}
                        </tr>
                      )),
                    )}
                {DAYS.every((day) => value[day].length === 0) && (
                  <tr>
                    <td colSpan={7} className="border border-gray-300 p-3">
                      Belum ada interval. Semua hari tidak tersedia.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>
      )}
    </section>
  );
}
