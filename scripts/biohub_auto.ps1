# ============================================================
# BIOHUB AUTO WORKFLOW — Otomatis Save Version + Submit
# Usage: .\biohub_auto.ps1
# ============================================================

$KAGGLE_USER = "miranggajakti"
$NOTEBOOK_CHALLENGER = "biohub-challenger-v1"
$NOTEBOOK_NEW = "biohub-new"
$COMPETITION = "biohub-cell-tracking-during-development"
$SUBMIT_DIR = "D:\biohub\submissions"

function Log($msg) {
    $time = Get-Date -Format "HH:mm:ss"
    Write-Host "[$time] $msg" -ForegroundColor Cyan
}

function LogOk($msg) {
    $time = Get-Date -Format "HH:mm:ss"
    Write-Host "[$time] OK: $msg" -ForegroundColor Green
}

function LogErr($msg) {
    $time = Get-Date -Format "HH:mm:ss"
    Write-Host "[$time] ERROR: $msg" -ForegroundColor Red
}

function Check-Kaggle {
    try {
        $null = kaggle --version 2>&1
        return $true
    } catch {
        LogErr "Kaggle CLI tidak ditemukan. Install: pip install kaggle"
        return $false
    }
}

function Get-NotebookStatus($notebook) {
    Log "Cek status notebook: $notebook"
    $result = kaggle kernels list --mine --search $notebook 2>&1
    return $result
}

function Run-Notebook($notebook) {
    Log "Trigger run notebook: $KAGGLE_USER/$notebook"
    # Pull latest version dulu
    kaggle kernels pull "$KAGGLE_USER/$notebook" -p "$SUBMIT_DIR\$notebook" 2>&1
    
    # Push/commit untuk trigger new run
    $meta = "$SUBMIT_DIR\$notebook\kernel-metadata.json"
    if (Test-Path $meta) {
        # Update language dan enable GPU
        $json = Get-Content $meta | ConvertFrom-Json
        $json.enable_gpu = $true
        $json.enable_internet = $false
        $json | ConvertTo-Json | Set-Content $meta
        
        Log "Push notebook untuk trigger run baru..."
        kaggle kernels push -p "$SUBMIT_DIR\$notebook"
        LogOk "Notebook $notebook di-trigger!"
    } else {
        LogErr "kernel-metadata.json tidak ditemukan di $SUBMIT_DIR\$notebook"
    }
}

function Wait-NotebookDone($notebook, $timeoutMinutes = 60) {
    Log "Menunggu notebook $notebook selesai (max $timeoutMinutes menit)..."
    $start = Get-Date
    $lastStatus = ""
    
    while ($true) {
        $elapsed = ((Get-Date) - $start).TotalMinutes
        if ($elapsed -gt $timeoutMinutes) {
            LogErr "Timeout setelah $timeoutMinutes menit!"
            return $false
        }
        
        $status = kaggle kernels status "$KAGGLE_USER/$notebook" 2>&1
        $statusStr = $status | Out-String
        
        if ($statusStr -ne $lastStatus) {
            Log "Status ($([int]$elapsed)m): $statusStr"
            $lastStatus = $statusStr
        }
        
        if ($statusStr -match "complete") {
            LogOk "Notebook selesai!"
            return $true
        }
        if ($statusStr -match "error" -or $statusStr -match "failed") {
            LogErr "Notebook gagal! Cek log di Kaggle."
            return $false
        }
        
        Start-Sleep -Seconds 60
    }
}

function Download-Output($notebook, $outDir) {
    $dir = "$SUBMIT_DIR\$outDir"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Log "Download output dari $notebook ke $dir..."
    kaggle kernels output "$KAGGLE_USER/$notebook" -p $dir 2>&1
    
    if (Test-Path "$dir\submission.csv") {
        LogOk "submission.csv berhasil didownload!"
        return $true
    } else {
        LogErr "submission.csv tidak ditemukan!"
        return $false
    }
}

function Score-Local($submissionCsv, $label) {
    $python = "D:\Miniconda3\envs\biohub\python.exe"
    $scoreScript = "D:\biohub\kaggle-cell-tracking-competition-main\scripts\evaluate.py"
    $geffDir = "$SUBMIT_DIR\${label}_geffs"
    $csvToGeff = "D:\biohub\kaggle-cell-tracking-competition-main\scripts\csv_to_geffs.py"
    
    Log "Convert CSV ke GEFF..."
    & $python $csvToGeff --csv $submissionCsv --out-dir $geffDir
    
    Log "Hitung local score..."
    $result = & $python $scoreScript `
        --pred-dir $geffDir `
        --gt-dir "D:\biohub\data\train" `
        --max-distance 7.0 2>&1
    
    $result | Out-String
    
    # Extract score
    $scoreLine = $result | Where-Object { $_ -match "score=" }
    if ($scoreLine) {
        LogOk "LOCAL SCORE ($label): $scoreLine"
    }
    return $result
}

function Submit-ToKaggle($submissionCsv, $message) {
    Log "Submit ke Kaggle competition..."
    kaggle competitions submit `
        -c $COMPETITION `
        -f $submissionCsv `
        -m $message 2>&1
    LogOk "Submitted! Cek LB score di kaggle.com/competitions/$COMPETITION/submissions"
}

function Show-Menu {
    Write-Host ""
    Write-Host "=================================" -ForegroundColor Yellow
    Write-Host "  BIOHUB AUTO WORKFLOW" -ForegroundColor Yellow
    Write-Host "=================================" -ForegroundColor Yellow
    Write-Host "1. Run challenger-v1 di Kaggle (GPU T4x2)"
    Write-Host "2. Download output challenger-v1"
    Write-Host "3. Hitung local score"
    Write-Host "4. Submit ke Kaggle competition"
    Write-Host "5. Full auto (run + tunggu + download + score + submit)"
    Write-Host "6. Cek status semua submissions"
    Write-Host "7. Lihat best scores"
    Write-Host "Q. Keluar"
    Write-Host ""
}

function Show-BestScores {
    Log "Mengambil submission history..."
    kaggle competitions submissions -c $COMPETITION 2>&1
}

function Full-AutoWorkflow {
    Log "=== FULL AUTO WORKFLOW DIMULAI ==="
    
    # Step 1: Trigger run
    Run-Notebook $NOTEBOOK_CHALLENGER
    
    # Step 2: Tunggu selesai
    $done = Wait-NotebookDone $NOTEBOOK_CHALLENGER 90
    if (-not $done) {
        LogErr "Workflow berhenti karena notebook gagal/timeout"
        return
    }
    
    # Step 3: Download output
    $timestamp = Get-Date -Format "yyyyMMdd_HHmm"
    $label = "auto_$timestamp"
    $downloaded = Download-Output $NOTEBOOK_CHALLENGER $label
    if (-not $downloaded) { return }
    
    $csv = "$SUBMIT_DIR\$label\submission.csv"
    
    # Step 4: Local score
    $cleanCsv = "$SUBMIT_DIR\$label\submission_clean.csv"
    if (Test-Path $cleanCsv) { $csv = $cleanCsv }
    Score-Local $csv $label
    
    # Step 5: Submit
    $msg = "Auto submit $timestamp - challenger-v1 divfix"
    Submit-ToKaggle $csv $msg
    
    LogOk "=== FULL AUTO WORKFLOW SELESAI ==="
}

# ============================================================
# MAIN
# ============================================================
if (-not (Check-Kaggle)) { exit 1 }

while ($true) {
    Show-Menu
    $choice = Read-Host "Pilih menu"
    
    switch ($choice.ToUpper()) {
        "1" { Run-Notebook $NOTEBOOK_CHALLENGER }
        "2" { 
            $ts = Get-Date -Format "yyyyMMdd_HHmm"
            Download-Output $NOTEBOOK_CHALLENGER "challenger_$ts"
        }
        "3" {
            $csv = Read-Host "Path ke submission.csv"
            $label = Read-Host "Label (contoh: v15)"
            Score-Local $csv $label
        }
        "4" {
            $csv = Read-Host "Path ke submission.csv"
            $msg = Read-Host "Pesan submit"
            Submit-ToKaggle $csv $msg
        }
        "5" { Full-AutoWorkflow }
        "6" { Show-BestScores }
        "7" { Show-BestScores }
        "Q" { 
            Log "Keluar."
            exit 0
        }
        default { LogErr "Pilihan tidak valid" }
    }
}
