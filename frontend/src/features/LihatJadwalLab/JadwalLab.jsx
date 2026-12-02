import LoadingSkeleton from '../../Components/Loading/Skeleton';
import { useSettings } from '../../Context/SettingsContext';
import { buildScheduleGrid } from '../../../../shared/schedule.mjs';
import React, { useState, useRef, useEffect, useCallback, useContext, useMemo } from 'react';
import Dashboard from '../../Layouts/Dashboard'; // Sesuaikan path jika perlu
import { AuthContext } from '../../Context/AuthContext'; // Sesuaikan path jika perlu
import { get } from '../../utils/api'; // Sesuaikan path jika perlu
import useTitle from '../../utils/useTitle'; // Sesuaikan path jika perlu
import Swal from 'sweetalert2';
import { FaCalendarAlt, FaSyncAlt, FaPrint } from 'react-icons/fa';
import { loadPdfTools } from '../../utils/loadPdfTools';

const swalErrorButtonClass = 'px-5 py-2 text-sm font-semibold text-center bg-red-500 text-white border-2 border-red-500 rounded-md active:scale-95 focus:outline-none hover:bg-red-600';

const HARI = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];
// Booking rowspans retain all configured period labels covered by that booking.
const periodLabels = (rows, index, day, span = 1) => rows.slice(index, index + span).map(row => row.dayPeriods[day]).filter(Boolean).join('\n');


// Helper untuk memformat Date object ke "YYYY-MM-DD" berdasarkan tanggal lokalnya
const formatDateToYYYYMMDD = (date) => {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0'); // Bulan (0-11) jadi +1
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
};

const getInfoMingguKalenderUntukGrid = (tanggalReferensiInput = new Date()) => {
  const tanggalKalkulasi = new Date(tanggalReferensiInput);
  let hariAcuanUntukGrid = new Date(tanggalKalkulasi.getFullYear(), tanggalKalkulasi.getMonth(), tanggalKalkulasi.getDate()); // Set ke 00:00 lokal

  const dayOfWeek = hariAcuanUntukGrid.getDay(); // 0 (Minggu) - 6 (Sabtu)

  if (dayOfWeek === 0) { // Minggu
    hariAcuanUntukGrid.setDate(hariAcuanUntukGrid.getDate() + 1);
  } else if (dayOfWeek === 6) { // Sabtu
    hariAcuanUntukGrid.setDate(hariAcuanUntukGrid.getDate() + 2);
  } else {
    hariAcuanUntukGrid.setDate(hariAcuanUntukGrid.getDate() - (dayOfWeek - 1));
  }

  const senin = new Date(hariAcuanUntukGrid.getFullYear(), hariAcuanUntukGrid.getMonth(), hariAcuanUntukGrid.getDate());
  const jumat = new Date(senin);
  jumat.setDate(senin.getDate() + 4);

  const startDateGridStr = formatDateToYYYYMMDD(senin);
  const endDateGridStr = formatDateToYYYYMMDD(jumat);
  
  // console.log(`[DEBUG getInfoMingguKalenderUntukGrid] Input: ${tanggalReferensiInput.toString()}, Senin Lokal: ${senin.toString()}, Jumat Lokal: ${jumat.toString()}, startDateGridStr: ${startDateGridStr}, endDateGridStr: ${endDateGridStr}`);
  
  return {
    start_date_grid: startDateGridStr,
    end_date_grid: endDateGridStr,
    display_grid: `${senin.toLocaleDateString('id-ID', { day: 'numeric', month: 'short' })} - ${jumat.toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric' })}`,
    refDateUntukGrid: senin,
  };
};

// Helper untuk mendapatkan periode 7 hari untuk PENGAMBILAN DATA API
// Menggunakan formatDateToYYYYMMDD agar konsisten jika API backend mengharapkan tanggal lokal "YYYY-MM-DD"
// Jika API backend mengharapkan tanggal UTC "YYYY-MM-DD", maka versi lama dengan toISOString().split('T')[0] mungkin lebih sesuai.
// Untuk saat ini kita buat konsisten dengan grid.
const getPeriodeDataTujuhHari = (tanggalMulaiReferensiInput = new Date()) => {
  const tanggalMulai = new Date(tanggalMulaiReferensiInput.getFullYear(), tanggalMulaiReferensiInput.getMonth(), tanggalMulaiReferensiInput.getDate()); // Set ke 00:00 lokal
  const tanggalSelesai = new Date(tanggalMulai);
  tanggalSelesai.setDate(tanggalMulai.getDate() + 6); // +6 hari untuk total 7 hari
  
  const startDateApiStr = formatDateToYYYYMMDD(tanggalMulai);
  const endDateApiStr = formatDateToYYYYMMDD(tanggalSelesai);

  // console.log(`[DEBUG getPeriodeDataTujuhHari] Input: ${tanggalMulaiReferensiInput.toString()}, Mulai API Lokal: ${tanggalMulai.toString()}, Selesai API Lokal: ${tanggalSelesai.toString()}, startDateApiStr: ${startDateApiStr}, endDateApiStr: ${endDateApiStr}`);

  return {
    start_date_api: startDateApiStr,
    end_date_api: endDateApiStr,
    display_api: `Data untuk: ${tanggalMulai.toLocaleDateString('id-ID', {day:'numeric', month:'short', year:'numeric'})} s/d ${tanggalSelesai.toLocaleDateString('id-ID', {day:'numeric', month:'short', year:'numeric'})}`,
    refDateUntukData: tanggalMulai,
  };
};

// Fungsi untuk mendapatkan warna berdasarkan ID unik (misal guru_id) dari palet terbatas
const getGuruColor = (() => {
  const colors = [
    [255, 235, 238], // Light Pink
    [225, 245, 254], // Light Blue
    [232, 245, 233], // Light Green
    [255, 243, 224], // Light Orange
    [243, 229, 245], // Light Purple
    [255, 253, 231], // Light Yellow
    [224, 242, 241], // Light Teal
    [239, 235, 233], // Light Brownish (atau ganti dengan warna lain yang lebih kontras)
  ];
  let colorIndex = 0;
  const assignedColors = new Map();

  return (guruId) => {
    if (!guruId) return [250, 250, 250]; // Warna netral untuk jadwal tanpa guru_id spesifik
    if (!assignedColors.has(guruId)) {
      assignedColors.set(guruId, colors[colorIndex % colors.length]);
      colorIndex++;
    }
    return assignedColors.get(guruId);
  };
})();


export default function LihatJadwalLab() {
  const printLock = useRef(false);
  const [isPrinting, setIsPrinting] = useState(false);
  const [printError, setPrintError] = useState('');
  useTitle('Lihat Jadwal Lab');
  const { state: authState, isLoading: authIsLoading } = useContext(AuthContext);
  const { role: userRole, lab_id_kepala: kepalaLabIdFromContext } = authState || {};


  const { settings: scheduleSettings } = useSettings();
  const [labs, setLabs] = useState([]);
  const [loadingLabs, setLoadingLabs] = useState(true);
  const [selectedLabId, setSelectedLabId] = useState('');
  const [namaSelectedLab, setNamaSelectedLab] = useState('');
  const [jadwalData, setJadwalData] = useState([]);
  const [isLoading, setIsLoading] = useState(false);
  
  const [modeTanggal, setModeTanggal] = useState('otomatis');
  const [referensiTanggalAwal, setReferensiTanggalAwal] = useState(new Date()); 

  const periodeDataUntukAPI = useMemo(() => getPeriodeDataTujuhHari(referensiTanggalAwal), [referensiTanggalAwal]);
  const tampilanMingguGrid = useMemo(() => getInfoMingguKalenderUntukGrid(referensiTanggalAwal), [referensiTanggalAwal]);
  
  const inputTanggalPilihan = useMemo(() => periodeDataUntukAPI.start_date_api, [periodeDataUntukAPI.start_date_api]);

  const { slots: JAM_SLOTS, grid: processedJadwal, rows: scheduleRows } = useMemo(
    () => buildScheduleGrid(jadwalData, tampilanMingguGrid.start_date_grid, scheduleSettings),
    [jadwalData, tampilanMingguGrid.start_date_grid, scheduleSettings]);

  useEffect(() => {
    const getLabsList = async () => {
        try {
            const labsResponse = await get('/lab/'); 
            const fetchedLabs = labsResponse.data || [];
            setLabs(fetchedLabs);
            console.log('DEBUG_LABS: Daftar Lab berhasil diambil ->', fetchedLabs);
            return fetchedLabs;
        } catch (err) {
            console.error("DEBUG_LABS_ERROR: Error fetching labs list:", err);
            setLabs([]);
            Swal.fire({
                title: 'Gagal Memuat Daftar Lab', text: err.message || err.error || 'Terjadi kesalahan saat mengambil daftar lab.', icon: 'error',
                confirmButtonText: 'OK', customClass: { confirmButton: swalErrorButtonClass, actions: 'flex justify-center mt-2' }, buttonsStyling: false,
            });
            return [];
        } finally {
            setLoadingLabs(false);
        }
    };
    if (userRole === 'Admin') {
      const initAdminLabs = async () => {
        await getLabsList();
        setSelectedLabId(''); 
        setNamaSelectedLab('');
      };
      initAdminLabs();
    } else if (userRole === 'Kepala Lab' && kepalaLabIdFromContext) { 
      setSelectedLabId(kepalaLabIdFromContext.toString());
      const fetchLabDetail = async () => {
          try {
            const labDetail = await get(`/lab/${kepalaLabIdFromContext}`); 
            setNamaSelectedLab(labDetail.data?.nama_lab || `Lab ID ${kepalaLabIdFromContext}`);
            console.log('DEBUG_KEPALA_LAB: Detail Lab Kepala Lab ->', labDetail.data);
          } catch (e) {
            setNamaSelectedLab(`Lab ID ${kepalaLabIdFromContext}`);
            console.error(`DEBUG_KEPALA_LAB_ERROR: Error fetching detail for lab ID ${kepalaLabIdFromContext}:`, e);
          } finally {
            setLoadingLabs(false);
          }
      }
      fetchLabDetail();
    } else if (userRole === 'Guru') {
      const initGuruLabs = async () => {
        await getLabsList(); 
        setSelectedLabId(''); 
        setNamaSelectedLab('');
      };
      initGuruLabs();
    } else {
      setLoadingLabs(false);
    }
  }, [userRole, kepalaLabIdFromContext]);

  const fetchJadwal = useCallback(async () => {
    console.log('[DEBUG_FETCH_JADWAL] CALLED. selectedLabId:', selectedLabId, 'Periode API (start_date_api, end_date_api):', periodeDataUntukAPI.start_date_api, periodeDataUntukAPI.end_date_api);
    if (!selectedLabId) {
      console.log('[DEBUG_FETCH_JADWAL] selectedLabId is EMPTY, returning.');
      setJadwalData([]);

      return;
    }
    
    setIsLoading(true);
    try {
      const params = {
        start_date: tampilanMingguGrid.start_date_grid,
        end_date: tampilanMingguGrid.end_date_grid,
        lab_id: selectedLabId,
      };
      console.log('[DEBUG_FETCH_JADWAL] API Request Params ->', params);
      const response = await get('/jadwal-lab', params); 
      
      console.log("[DEBUG_FETCH_JADWAL] Raw API Response for /jadwal-lab ->", JSON.stringify(response, null, 2));
      if (response && response.data && Array.isArray(response.data)) {
        response.data.forEach(item => {
          console.log(`[DEBUG_FETCH_JADWAL_ITEM] Item ID: ${item.jadwal_id}, Raw item.tanggal from API: '${item.tanggal}', Mulai: '${item.jam_mulai}', Selesai: '${item.jam_selesai}'`);
        });
      }
      setJadwalData(response.data || []);

    } catch (err) {
      console.error("[DEBUG_FETCH_JADWAL_ERROR] Error fetching jadwal lab:", err.response ? err.response.data : err.message);
      setJadwalData([]);
      const errorMessage = err.response?.data?.message || err.message || 'Terjadi kesalahan saat memuat jadwal.';
      Swal.fire({
        title: 'Gagal Memuat Jadwal', text: errorMessage, icon: 'error',
        confirmButtonText: 'OK', customClass: { confirmButton: swalErrorButtonClass, actions: 'flex justify-center mt-2' }, buttonsStyling: false,
      });
    } finally { setIsLoading(false); }
  }, [selectedLabId, periodeDataUntukAPI, tampilanMingguGrid]); // Hanya periodeDataUntukAPI karena start_date_api dan end_date_api ada di dalamnya

  useEffect(() => {
    console.log('DEBUG_EFFECT_FETCH_TRIGGER: Effect for fetchJadwal TRIGGERED. current selectedLabId:', selectedLabId);
    if (selectedLabId) { 
        fetchJadwal();
    } else {
        setJadwalData([]);
  
    }
  }, [fetchJadwal, selectedLabId]);


  const handleLabChange = (event) => {
    const newLabId = event.target.value;
    console.log('DEBUG_HANDLE_LAB_CHANGE: Lab selected by Guru/Admin ->', newLabId);
    setSelectedLabId(newLabId);
    const selectedLabObj = labs.find(lab => lab.lab_id.toString() === newLabId);
    setNamaSelectedLab(selectedLabObj ? selectedLabObj.nama_lab : '');
  };
  
  const gantiPeriodeData = (offset) => {
    setModeTanggal('manual');
    const refLama = referensiTanggalAwal;
    const refBaru = new Date(refLama);
    refBaru.setDate(refLama.getDate() + offset * 7); 
    console.log('[DEBUG_PERIODE] gantiPeriodeData, referensiTanggalAwal lama ->', refLama.toISOString());
    setReferensiTanggalAwal(refBaru);
    console.log('[DEBUG_PERIODE] gantiPeriodeData, referensiTanggalAwal baru ->', refBaru.toISOString());
  };

  const handleTanggalManualChange = (event) => {
    const tanggalDipilihString = event.target.value; 
    if (tanggalDipilihString) {
      setModeTanggal('manual');
      const [year, month, day] = tanggalDipilihString.split('-').map(Number);
      const tanggalBaru = new Date(year, month - 1, day); 
      
      console.log('[DEBUG_PERIODE] handleTanggalManualChange, tanggalDipilihString:', tanggalDipilihString);
      setReferensiTanggalAwal(tanggalBaru);
      console.log('[DEBUG_PERIODE] handleTanggalManualChange, referensiTanggalAwal baru ->', tanggalBaru.toISOString());
    }
  };

  const kembaliKeModeOtomatis = () => {
    setModeTanggal('otomatis');
    const tanggalHariIni = new Date(); 
    console.log('[DEBUG_PERIODE] kembaliKeModeOtomatis, tanggalHariIni (local) ->', tanggalHariIni.toString());
    setReferensiTanggalAwal(tanggalHariIni); 
    console.log('[DEBUG_PERIODE] kembaliKeModeOtomatis, referensiTanggalAwal baru (local) ->', tanggalHariIni.toISOString());
  };

const handleCetakJadwal = async () => {
    if (!selectedLabId && (userRole === 'Admin' || userRole === 'Guru')) {
        Swal.fire('Info', 'Silakan pilih laboratorium terlebih dahulu.', 'info');
        return;
    }
    
    const adaDataDiGrid = Object.values(processedJadwal).some(hari => 
        Object.values(hari).some(jadwal => jadwal?.isStartCell)
    );

    if (!adaDataDiGrid) {
        Swal.fire('Info', 'Tidak ada data jadwal untuk dicetak pada tampilan grid minggu ini.', 'info');
        return;
    }

    if (printLock.current) return;
    printLock.current = true;
    setIsPrinting(true);
    setPrintError('');
    try {
      const { jsPDF, autoTable } = await loadPdfTools();
      const doc = new jsPDF({ orientation: 'landscape', unit: 'mm', format: 'a4' });
      const pageWidth = doc.internal.pageSize.getWidth();
      const margin = 10;

      doc.setFontSize(14);
      doc.setFont('helvetica', 'bold');
      const namaLabUntukCetak = namaSelectedLab || (selectedLabId ? `Lab ID ${selectedLabId}` : 'Nama Lab Tidak Diketahui');
      doc.text(`Jadwal Laboratorium: ${namaLabUntukCetak}`, pageWidth / 2, margin + 2, { align: 'center' });
    
      doc.setFontSize(9);
      doc.setFont('helvetica', 'normal');
      doc.text(`Periode Tampilan Grid: ${tampilanMingguGrid.display_grid}`, pageWidth / 2, margin + 7, { align: 'center' });
      doc.text(`Periode Data Aktual (API): ${periodeDataUntukAPI.display_api}`, pageWidth / 2, margin + 11, { align: 'center' });
      doc.text(`Tanggal Cetak: ${new Date().toLocaleDateString('id-ID', { day: '2-digit', month: 'long', year: 'numeric' })}`, pageWidth - margin, margin + 2, { align: 'right' });

      const head = [[
          { content: "Waktu", styles: { halign: 'center', fontSize: 7, cellWidth: 28 } },
          { content: "Jam Pelajaran Ke", styles: { halign: 'center', fontSize: 7, cellWidth: 28 } },
          ...HARI.map(hari => ({ content: hari, styles: { halign: 'center', fontStyle: 'bold', fillColor: [107, 33, 168], textColor: 255, fontSize: 7, minCellHeight: 7 } }))
      ]];

      const body = [];
      const guruColorsLegend = new Map(); 

      JAM_SLOTS.forEach((jam, index) => {
          const rowData = [];
          rowData.push({
              content: scheduleRows[index].time,
              styles: { halign: 'center', fontStyle: 'bold', fontSize: 6, cellWidth: 28, minCellHeight: 7 }
          });
          rowData.push({content: scheduleRows[index].lessonNumber, styles: {halign:'center', fontSize:6, ...(scheduleRows[index].isBreak ? {fillColor:[254,202,202]} : {})}});

          HARI.forEach(hari => {
              const jadwalItem = processedJadwal[hari]?.[jam];
            
              if (jadwalItem?.isStartCell) {
                  const guruColor = getGuruColor(jadwalItem.guru_id);
                  if (jadwalItem.guru_id && jadwalItem.nama_guru && !guruColorsLegend.has(jadwalItem.guru_id)) {
                      guruColorsLegend.set(jadwalItem.guru_id, { nama: jadwalItem.nama_guru, color: guruColor });
                  }
                  rowData.push({
                      content: `${periodLabels(scheduleRows, index, hari, jadwalItem.rowspan)}\n${jadwalItem.kelas || '-'}\n${jadwalItem.mata_pelajaran || '-'}\n(${jadwalItem.nama_guru || '-'})` +
                               `${jadwalItem.kegiatan ? `\nKeg: ${jadwalItem.kegiatan.substring(0,18)}${jadwalItem.kegiatan.length > 18 ? '...' : ''}` : ''}`,
                      rowSpan: jadwalItem.rowspan,
                      styles: { 
                          fillColor: guruColor, 
                          valign: 'middle', 
                          halign: 'center',
                          fontSize: 5.5,
                          minCellHeight: 10 * (jadwalItem.rowspan || 1) 
                      }
                  });
              } else if (jadwalItem?.isOccupiedByOther) {
                  // Sel ini ditutupi oleh rowspan, jadi tidak perlu ditambahkan ke rowData
              } else {
                  rowData.push({ content: [periodLabels(scheduleRows, index, hari), jadwalItem?.isBreak ? 'Istirahat (tidak tersedia)' : jadwalItem?.isUnavailable ? 'Tidak tersedia' : ''].filter(Boolean).join('\n'), styles: { minCellHeight: 10 } });
              }
          });
          body.push(rowData);
      });

      const columnWidth = (pageWidth - (margin*2) - 56) / 5;
      const columnStyles = {
          0: { cellWidth: 28 },
          1: { cellWidth: 28 },
          2: { cellWidth: columnWidth },
          3: { cellWidth: columnWidth },
          4: { cellWidth: columnWidth },
          5: { cellWidth: columnWidth },
          6: { cellWidth: columnWidth },
      };
    
      // Jika tidak ada kolom sama sekali (misalnya karena HARI kosong, atau hanya kolom Jam)
      // Autotable mungkin error. Ini hanya pengaman, HARI seharusnya tidak kosong.
      const finalColumnStyles = HARI.length > 0 ? columnStyles : { 0: { cellWidth: 'auto'} };


      autoTable(doc, {
          head: head,
          body: body,
          startY: margin + 18,
          theme: 'grid',
          styles: { fontSize: 5.5, cellPadding: 0.7, halign: 'center', valign: 'middle', overflow: 'linebreak', lineWidth: 0.1, lineColor: [180,180,180] },
          columnStyles: finalColumnStyles,
          didDrawPage: (data) => {
              if (guruColorsLegend.size > 0 && data.pageNumber === doc.getNumberOfPages()) {
                  let legendY = data.cursor.y + 7; 
                  const legendX = margin;
                  const legendItemHeight = 4;
                  const legendColorBoxSize = 3;
                  const legendTextOffsetX = 4;
                  const maxLegendItemsPerPage = 10; // Perkiraan
                  let itemsOnCurrentPage = 0;

                  const drawLegendHeader = (yPos) => {
                      doc.setFontSize(8);
                      doc.setFont('helvetica', 'bold');
                      doc.text("Legenda Warna Guru:", legendX, yPos);
                      doc.setFont('helvetica', 'normal');
                      return yPos + legendItemHeight;
                  };
                
                  legendY = drawLegendHeader(legendY);

                  Array.from(guruColorsLegend.values()).forEach((info) => {
                      if (legendY > doc.internal.pageSize.getHeight() - (margin + 5) || itemsOnCurrentPage >= maxLegendItemsPerPage) {
                          doc.addPage();
                          legendY = margin + 7;
                          legendY = drawLegendHeader(legendY);
                          itemsOnCurrentPage = 0;
                      }
                      doc.setFillColor(info.color[0], info.color[1], info.color[2]);
                      doc.rect(legendX, legendY - (legendColorBoxSize/2) -1 , legendColorBoxSize, legendColorBoxSize, 'F'); 
                      doc.text(`${info.nama || 'Tidak Diketahui'}`, legendX + legendTextOffsetX, legendY);
                      legendY += legendItemHeight;
                      itemsOnCurrentPage++;
                  });
              }
          }
      });
    
      const namaFileLab = (namaSelectedLab || `Lab_ID_${selectedLabId}` || 'Jadwal_Lab').replace(/[\s/]/g, '_');
      doc.save(`Jadwal_${namaFileLab}_${tampilanMingguGrid.start_date_grid}_hingga_${tampilanMingguGrid.end_date_grid}.pdf`);
    } catch {
      setPrintError('Gagal membuat PDF. Periksa koneksi lalu coba cetak kembali.');
    } finally {
      printLock.current = false;
      setIsPrinting(false);
    }
};


  if (authIsLoading) return <Dashboard><LoadingSkeleton label="Memverifikasi autentikasi..." /></Dashboard>;
  if (!userRole) return <Dashboard><div className="p-6 text-center">Silakan login untuk melihat jadwal.</div></Dashboard>;

  const isLabValidForDisplay = !!selectedLabId; 
  console.log('DEBUG_RENDER: isLabValidForDisplay ->', isLabValidForDisplay, 'selectedLabId ->', selectedLabId, 'isLoading ->', isLoading, 'jadwalData.length ->', jadwalData.length);

  return (
    <Dashboard>
      {printError && <p role="alert" className="p-3 text-red-700">{printError}</p>}
      <div className="p-4 md:p-6 space-y-6">
        <div className="flex flex-col sm:flex-row justify-between items-center gap-3 mb-6">
          <h1 className="text-2xl font-semibold text-gray-800">Lihat Jadwal Laboratorium</h1>
          {(userRole === 'Admin' || userRole === 'Guru') && (
            <div className="w-full sm:w-auto sm:min-w-[200px] md:min-w-[250px]">
              <select id="labFilterJadwal" value={selectedLabId} onChange={handleLabChange}
                className="bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-maroon focus:border-maroon block w-full p-2.5"
                disabled={isLoading || labs.length === 0}>
                <option value="">{(labs.length === 0 && !isLoading && userRole !== 'Kepala Lab') ? 'Tidak ada lab' : 'Pilih Laboratorium'}</option>
                {labs.map(lab => (<option key={lab.lab_id} value={lab.lab_id.toString()}>{lab.nama_lab}</option>))}
              </select>
            </div>
          )}
          {userRole === 'Kepala Lab' && namaSelectedLab && ( 
              <div className="text-lg font-medium text-gray-700">{namaSelectedLab}</div>
          )}
        </div>

        <div className="mb-4 p-4 bg-gray-50 rounded-lg shadow-sm space-y-3">
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 items-center">
            <button onClick={() => gantiPeriodeData(-1)} disabled={isLoading}
              className="min-h-11 px-4 py-2 bg-maroon text-white rounded-md hover:bg-maroon/90 hover:shadow-md active:scale-95 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-maroon focus-visible:ring-offset-2 disabled:opacity-50 disabled:pointer-events-none transition-all duration-150 text-sm flex items-center justify-center gap-2">
              &lt; <span className="inline">Periode Seb.</span>
            </button>
            <div className="text-center">
              <div className="text-lg font-semibold text-gray-700">
                {tampilanMingguGrid.display_grid}
              </div>
              <div className="text-xs text-gray-500 mt-1">
                (Mode: {modeTanggal})
              </div>
            </div>
            <button onClick={() => gantiPeriodeData(1)} disabled={isLoading}
              className="min-h-11 px-4 py-2 bg-maroon text-white rounded-md hover:bg-maroon/90 hover:shadow-md active:scale-95 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-maroon focus-visible:ring-offset-2 disabled:opacity-50 disabled:pointer-events-none transition-all duration-150 text-sm flex items-center justify-center gap-2">
              <span className="inline">Periode Berik.</span> &gt;
            </button>
          </div>
          <div className="flex flex-col sm:flex-row items-center justify-center gap-3 pt-3 border-t border-gray-200">
            <button onClick={kembaliKeModeOtomatis}
              disabled={isLoading || modeTanggal === 'otomatis'}
              className="w-full sm:w-auto px-4 py-2 text-sm bg-maroon text-white rounded-md hover:bg-maroon/90 hover:shadow-md active:scale-95 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-maroon focus-visible:ring-offset-2 disabled:opacity-50 disabled:pointer-events-none transition-all duration-150 flex items-center justify-center gap-2"
              title="Lihat data untuk 7 hari mulai hari ini">
              <FaSyncAlt /> 7 Hari (Hari Ini)
            </button>
            <div className="w-full sm:w-auto relative flex items-center">
                <label htmlFor="inputTanggalManual" className="sr-only">Pilih Tanggal Awal Periode Data</label>
                <FaCalendarAlt className="absolute left-3 top-1/2 transform -translate-y-1/2 text-gray-400" />
                <input type="date" id="inputTanggalManual" value={inputTanggalPilihan}
                    onChange={handleTanggalManualChange} disabled={isLoading}
                    className="w-full bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-maroon focus:border-maroon block p-2.5 pl-10"
                    title="Pilih tanggal awal untuk periode data 7 hari" />
            </div>
          </div>
            <p className="text-xs text-center text-gray-500 mt-1">{periodeDataUntukAPI.display_api}</p>
        </div>
        
        {isLabValidForDisplay && !isLoading && (userRole === 'Admin' || userRole === 'Kepala Lab') && (
            <div className="flex justify-end mb-4">
                <button disabled={isPrinting} aria-busy={isPrinting} onClick={handleCetakJadwal}
                    className="min-h-11 px-4 py-2 bg-maroon text-white rounded-md hover:bg-maroon/90 hover:shadow-md active:scale-95 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-maroon focus-visible:ring-offset-2 transition-all duration-150 flex items-center gap-2 text-sm"
                    title="Cetak Jadwal Mingguan (Grid)">
                    {isPrinting && <span role="status">Menyiapkan PDF… </span>}<FaPrint /> Cetak Jadwal Grid
                </button>
            </div>
        )}

        {loadingLabs && labs.length === 0 && <LoadingSkeleton variant="form" rows={1} label="Memuat laboratorium..." />}
        {isLoading && jadwalData.length === 0 && <LoadingSkeleton variant="table" label="Memuat jadwal..." />}

        {!isLoading && (userRole === 'Admin' || userRole === 'Guru') && !selectedLabId && (
            <div className="text-center py-10 text-gray-500 bg-white rounded-lg shadow"> Silakan pilih laboratorium untuk menampilkan jadwal. </div>
        )}

        {!isLoading && isLabValidForDisplay && jadwalData.length === 0 && (
            <div className="text-center py-10 text-gray-500 bg-white rounded-lg shadow"> Tidak ada jadwal untuk laboratorium dan periode data yang dipilih. </div>
        )}

        {isLabValidForDisplay && jadwalData.length > 0 && (
          <div>
          <p className="schedule-scroll-hint">Geser tabel untuk melihat semua hari ↔</p>
          <div tabIndex={0} role="region" aria-label="Jadwal mingguan, geser untuk melihat semua hari" className="schedule-table table-scroll-region bg-white rounded-lg shadow">
            <table className="min-w-full w-full border-collapse border border-gray-300">
              <thead>
                <tr className="bg-gray-100">
                  <th className="p-2 border border-gray-300 text-center text-sm font-semibold text-gray-700 whitespace-nowrap bg-maroon/10">Waktu</th>
                  <th className="p-2 border border-gray-300 text-center text-sm font-semibold text-gray-700 bg-maroon/10">Jam Pelajaran Ke</th>
                  {HARI.map(hari => ( <th key={hari} className="p-3 border border-gray-300 text-center text-sm font-semibold text-gray-700 min-w-[150px] sm:min-w-[180px] md:min-w-[200px]">{hari}</th> ))}
                </tr>
              </thead>
              <tbody>
                {Object.keys(processedJadwal).length > 0 && JAM_SLOTS.map((jam, index) => (
                  <tr key={jam}>
                    <td className="p-2 border border-gray-300 text-sm text-gray-700 text-center whitespace-nowrap bg-green-50">{scheduleRows[index].time}</td>
                    <td className={`p-2 border border-gray-300 text-sm text-gray-700 text-center ${scheduleRows[index].isBreak ? 'bg-red-100' : ''}`}>{scheduleRows[index].lessonNumber}</td>
                    {HARI.map(hari => {
                      const jadwalItem = processedJadwal[hari]?.[jam];
                      if (jadwalItem?.isStartCell) {
                        return (
                          <td key={`${hari}-${jam}`} 
                            className="p-2 border border-gray-300 align-top relative hover:brightness-95 transition-[filter] duration-150"
                            style={{ backgroundColor: `rgb(${getGuruColor(jadwalItem.guru_id).join(',')})` }} // Dinamis background color
                            rowSpan={jadwalItem.rowspan}>
                            <div className="text-xs text-gray-800 h-full flex flex-col justify-start"> {/* Warna teks bisa disesuaikan agar kontras */}
                              <p className="whitespace-pre-line text-[11px] font-medium">{periodLabels(scheduleRows, index, hari, jadwalItem.rowspan)}</p>
                              <p className="font-semibold">{jadwalItem.kelas}</p>
                              <p>{jadwalItem.mata_pelajaran}</p>
                              <p className="text-gray-600 text-[11px]">({jadwalItem.nama_guru})</p>
                              {jadwalItem.kegiatan && <p className="mt-1 text-gray-500 text-[10px] italic" title={jadwalItem.kegiatan}>{jadwalItem.kegiatan.length > 25 ? jadwalItem.kegiatan.substring(0,25) + '...' : jadwalItem.kegiatan}</p>}
                            </div>
                          </td>
                        );
                      } else if (jadwalItem?.isOccupiedByOther) {
                        return null; 
                      } else {
                        return <td key={`${hari}-${jam}`} className={`p-2 border border-gray-300 text-center text-xs ${jadwalItem?.isBreak ? 'bg-red-100 text-red-800' : jadwalItem?.isUnavailable ? 'bg-gray-100 text-gray-600' : 'text-gray-600'}`}><span className="block mb-1 font-medium text-gray-700">{periodLabels(scheduleRows, index, hari)}</span>{jadwalItem?.isBreak ? 'Istirahat (tidak tersedia)' : jadwalItem?.isUnavailable ? 'Tidak tersedia' : ''}</td>;
                      }
                    })}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          </div>
        )}
      </div>
    </Dashboard>
  );
}
