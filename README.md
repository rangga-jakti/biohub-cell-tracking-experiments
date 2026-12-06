# Biohub Cell Tracking: eksperimen dan analisis

Studi kasus dari kompetisi Kaggle **Biohub - Cell Tracking During Development**:
melacak sel zebrafish di video mikroskop 3D dan mendeteksi pembelahan sel.

**Halaman web:** [Studi kasus](https://rangga-jakti.github.io/biohub-cell-tracking-experiments/)

## Hasil

| | |
|---|---|
| Peringkat akhir | **1850 dari 3.947 tim** (Â± 47% teratas) |
| Skor private akhir | **0,90387** (juara 1: 0,97759) |
| Jumlah submission | 15 (juara 1: 119) |

## Apa yang saya bangun

- **Kerangka eksperimen**: satu perubahan per run, dibandingkan dengan baseline.
- **Analisis kegagalan**: menelusuri kenapa deteksi pembelahan selalu 0.
- **Skrip evaluasi dan injeksi**: konversi CSV ke graf, skor lokal, uji coba penyuntikan pembelahan.
- **Otomasi**: push notebook, pantau status, unduh output, hitung skor, lewat Kaggle CLI dan PowerShell.

## Kredit

Pipeline dasar (UNet temporal 3D, transformer node, solver ILP) berasal dari **notebook publik di Kaggle**.
Notebook itu **tidak disertakan** di repo ini. Skrip evaluasi resmi (`evaluate.py`, `csv_to_geffs.py`)
berasal dari repo kompetisi: https://github.com/royerlab/kaggle-cell-tracking-competition.
Repo ini hanya berisi pekerjaan saya di atasnya.

## Eksperimen

Data lengkap: [`results/experiments.csv`](results/experiments.csv).

| Eksperimen | Skor LB publik | Kesimpulan |
|---|---|---|
| Baseline biohub-new | 0,887 | titik awal |
| Banyak parameter diubah sekaligus | 0,885 | tidak bisa menentukan penyebab |
| Hanya panjang track minimum 6â†’3 | 0,885 | bukan penyebab |
| Pipeline dua seed (versi awal) | 0,926 | terbaik di publik |
| Pipeline dua seed (versi akhir) | 0,905 (private 0,892) | turun dari versi awal |
| Parameter pembelahan dilonggarkan | 0,905 | `div_jaccard` tetap 0,0 |
| Injeksi 1.545 pembelahan (lokal) | skor lokal 0,880 | 1.176 false positive, TP = 0 |
| Injeksi 6 pembelahan (lokal) | skor lokal 0,885 | 1 false positive, TP = 0 |

## Temuan

1. **Pembelahan sangat langka.** Di 199 video latih ada 151 pembelahan (rata-rata 0,76 per video):
   26 pada video berawalan `44b6`, 125 pada `6bba`. Memaksa banyak pembelahan menghasilkan false positive.
2. **Skor lokal tidak mewakili leaderboard.** Proxy lokal 0,92 sampai 0,93, leaderboard 0,89 sampai 0,91.
   Dari publik ke private juga turun sekitar 0,013 (0,9052 â†’ 0,8917 untuk satu versi).
3. **Deteksi pembelahan gagal sebelum tahap geometri.** Statistik run (`safe_division_geometric_candidates`)
   menunjukkan 0 kandidat, jadi melonggarkan ambang jarak saja tidak cukup.

## Keterbatasan (yang saya tahu)

- Skor private akhir 0,90387 berasal dari submission yang tidak saya petakan ke versi tertentu.
- Dugaan bahwa versi awal lebih baik karena ambang deteksi 0,95 (bukan 0,96875) dan checkpoint
  DeepCenter yang berbeda **belum diuji**; run pemulihannya tidak sempat berjalan.
- Pada percobaan injeksi, skor lokal submission yang sama sebelum injeksi tidak saya ukur,
  jadi penurunan tidak bisa sepenuhnya dikaitkan ke injeksi. Yang pasti: tidak ada pembelahan yang cocok (TP = 0).

## Isi repo

```
scripts/biohub_auto.ps1        menu otomasi Kaggle CLI (push, status, download, skor)
scripts/count_gt_div.py        menghitung pembelahan ground truth per video
scripts/analyze_div.py         analisis node orphan dan derajat keluar pada submission
scripts/inject_divisions2.py   uji coba penyuntikan pembelahan secara konservatif
results/experiments.csv        ringkasan eksperimen
```

## Cara pakai

Prasyarat: Kaggle CLI yang sudah login, Python dengan `pandas`, `numpy`, `tracksdata`, `geff`,
dan skrip evaluasi dari repo kompetisi. Data kompetisi **tidak disertakan** dan tunduk pada aturan kompetisi.
Path di skrip memakai `D:\biohub`; sesuaikan dengan lokasi kamu.

```powershell
powershell -ExecutionPolicy Bypass -File scripts\biohub_auto.ps1
```

Catatan: kompetisi ini hanya menerima submission lewat notebook, jadi opsi "submit CSV" di skrip
tidak berfungsi. Gunakan push notebook, lalu submit dari halaman kompetisi.

## Lisensi

MIT untuk kode di repo ini. Lihat `LICENSE`.