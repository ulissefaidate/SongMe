<#
  Canto - bootstrap installer (runs on the user's PC, started by Canto-Setup.exe)

  What it does, in order:
    1. installs a PRIVATE copy of Python 3.11 (the system Python is never touched)
    2. downloads the latest Canto release from GitHub (the "app" folder)
    3. downloads ffmpeg
    4. detects an NVIDIA GPU and installs the matching PyTorch (GPU or CPU)
    5. installs the libraries, with the PyTorch version locked (constraints.txt)
    6. tries the optional libraries (WhisperX); a failure here is not fatal
    7. writes state.json (installed version, PyTorch flavour, hash of the requirements)

  It is IDEMPOTENT: running it again repairs whatever is missing and updates the app,
  without touching the "data" folder (your prepared songs).

  Layout under InstallDir:
    env\python   private Python        env\bin   ffmpeg
    app          Canto code (replaced on updates)
    data         prepared songs, reports, logs (NEVER deleted by updates)
    state.json   what is installed
#>
param(
    [Parameter(Mandatory = $true)][string]$InstallDir,
    [Parameter(Mandatory = $true)][string]$Repo,
    [switch]$Reinstall                       # wipe env\ and install everything again
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"     # makes Invoke-WebRequest MUCH faster
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$PythonVersion = "3.11.9"
# Official PSF NuGet package: full portable Python (no registry edits, never touches system Python)
$PythonUrl = "https://api.nuget.org/v3-flatcontainer/python/$PythonVersion/python.$PythonVersion.nupkg"
$FfmpegUrls = @(
    "https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip",
    "https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip"
)

$EnvDir = Join-Path $InstallDir "env"
$PyDir = Join-Path $EnvDir "python"
$BinDir = Join-Path $EnvDir "bin"
$AppDir = Join-Path $InstallDir "app"
$AppNew = Join-Path $InstallDir "app.new"
$AppBak = Join-Path $InstallDir "app.bak"
$DataDir = Join-Path $InstallDir "data"
$StateFile = Join-Path $InstallDir "state.json"
$Py = Join-Path $PyDir "python.exe"
$Tmp = Join-Path $env:TEMP "canto-setup"

New-Item -ItemType Directory -Force -Path $DataDir, $Tmp | Out-Null
Start-Transcript -Path (Join-Path $DataDir "install.log") -Append | Out-Null

function Step($text) { Write-Host ""; Write-Host "=== $text ===" -ForegroundColor Cyan }

function Get-File($Url, $Dest) {
    # download with 3 attempts (home connections drop now and then)
    for ($i = 1; $i -le 3; $i++) {
        try {
            Invoke-WebRequest -Uri $Url -OutFile $Dest -UseBasicParsing -Headers @{ "User-Agent" = "CantoInstaller" }
            return
        } catch {
            Write-Host "  download non riuscito (tentativo $i/3): $($_.Exception.Message)" -ForegroundColor Yellow
            Start-Sleep -Seconds 3
        }
    }
    throw "Impossibile scaricare $Url"
}

function Run-Py {
    # run the private Python and stop if it fails
    & $Py @args
    if ($LASTEXITCODE -ne 0) { throw "Comando fallito: python $($args -join ' ')" }
}

function Get-DepsHash($Dir) {
    # SHA-256 of requirements.txt + constraints.txt (the launcher computes the same value)
    $bytes = [System.IO.File]::ReadAllBytes((Join-Path $Dir "requirements.txt")) + [System.IO.File]::ReadAllBytes((Join-Path $Dir "constraints.txt"))
    $h = [System.Security.Cryptography.SHA256]::Create().ComputeHash($bytes)
    return ([System.BitConverter]::ToString($h)).Replace("-", "").ToLower()
}

try {
    if ($Reinstall -and (Test-Path $EnvDir)) {
        Step "Reinstallazione: cancello i componenti precedenti"
        Remove-Item -Recurse -Force $EnvDir
    }
    New-Item -ItemType Directory -Force -Path $EnvDir, $BinDir | Out-Null

    # ---- 1. private Python -------------------------------------------------------------------
    Step "1/6  Python $PythonVersion (copia privata)"
    if (Test-Path $Py) {
        Write-Host "  gia' installato"
    } else {
        $pyzip = Join-Path $Tmp "python-$PythonVersion.zip"
        $pytmp = Join-Path $EnvDir "python.tmp"
        Get-File $PythonUrl $pyzip
        if (Test-Path $pytmp) { Remove-Item -Recurse -Force $pytmp }
        Expand-Archive -Path $pyzip -DestinationPath $pytmp -Force
        if (Test-Path $PyDir) { Remove-Item -Recurse -Force $PyDir }
        Move-Item -Path (Join-Path $pytmp "tools") -Destination $PyDir
        Remove-Item -Recurse -Force $pytmp
        if (-not (Test-Path $Py)) { throw "Estrazione di Python fallita: $Py non trovato" }
    }
    if (-not (Test-Path (Join-Path $PyDir "Scripts\pip.exe"))) {
        Run-Py -m ensurepip --upgrade
    }
    Run-Py -m pip install --upgrade pip --quiet

    # ---- 2. Canto code from the latest GitHub release ----------------------------------------
    Step "2/6  Canto (ultima versione pubblicata)"
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers @{ "User-Agent" = "CantoInstaller" }
    $asset = $rel.assets | Where-Object { $_.name -like "canto-app-*.zip" } | Select-Object -First 1
    if (-not $asset) { throw "Nessun file canto-app-*.zip nella release $($rel.tag_name) di $Repo" }
    $zip = Join-Path $Tmp $asset.name
    Get-File $asset.browser_download_url $zip
    if (Test-Path $AppNew) { Remove-Item -Recurse -Force $AppNew }
    Expand-Archive -Path $zip -DestinationPath $AppNew -Force
    if (-not (Test-Path (Join-Path $AppNew "canto_gui.py"))) { throw "Il pacchetto scaricato non e' valido" }
    if (Test-Path $AppBak) { Remove-Item -Recurse -Force $AppBak }
    if (Test-Path $AppDir) { Rename-Item $AppDir $AppBak }
    Rename-Item $AppNew $AppDir                       # swap: the old version is kept until the end
    Write-Host "  installata la versione $($rel.tag_name)"

    # ---- 3. ffmpeg ---------------------------------------------------------------------------
    Step "3/6  ffmpeg"
    if (Test-Path (Join-Path $BinDir "ffmpeg.exe")) {
        Write-Host "  gia' installato"
    } else {
        $ffzip = Join-Path $Tmp "ffmpeg.zip"
        $ok = $false
        foreach ($u in $FfmpegUrls) {
            try { Get-File $u $ffzip; $ok = $true; break } catch { Write-Host "  provo un altro indirizzo..." -ForegroundColor Yellow }
        }
        if (-not $ok) { throw "Impossibile scaricare ffmpeg" }
        $ffdir = Join-Path $Tmp "ffmpeg"
        if (Test-Path $ffdir) { Remove-Item -Recurse -Force $ffdir }
        Expand-Archive -Path $ffzip -DestinationPath $ffdir -Force
        $exe = Get-ChildItem -Path $ffdir -Recurse -Filter ffmpeg.exe | Select-Object -First 1
        Copy-Item $exe.FullName $BinDir
        $probe = Join-Path $exe.DirectoryName "ffprobe.exe"       # Demucs needs ffprobe too
        if (Test-Path $probe) { Copy-Item $probe $BinDir }
    }

    # ---- 4. PyTorch: GPU or CPU --------------------------------------------------------------
    Step "4/6  PyTorch (GPU o CPU)"
    $pin = (Select-String -Path (Join-Path $AppDir "constraints.txt") -Pattern '^torch==(.+)$').Matches[0].Groups[1].Value.Trim()
    $flavor = "cpu"
    $nvidiaSmi = $null
    $cmd = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if ($cmd) {
        $nvidiaSmi = $cmd.Source
    } else {
        foreach ($cand in @(
            (Join-Path $env:WINDIR "Sysnative\nvidia-smi.exe"),
            (Join-Path $env:ProgramFiles "NVIDIA Corporation\NVSMI\nvidia-smi.exe")
        )) {
            if (Test-Path $cand) { $nvidiaSmi = $cand; break }
        }
    }
    if ($env:CANTO_TORCH) {
        $flavor = $env:CANTO_TORCH                                 # manual override: cpu | cu126 | cu128
    } elseif ($nvidiaSmi) {
        $smi = (& $nvidiaSmi 2>$null | Out-String)
        if ($smi -match "CUDA Version:\s*(\d+)\.(\d+)") {
            $major = [int]$Matches[1]; $minor = [int]$Matches[2]
            if ($major -gt 12 -or ($major -eq 12 -and $minor -ge 8)) { $flavor = "cu128" }
            elseif ($major -eq 12 -and $minor -ge 6) { $flavor = "cu126" }
            else { Write-Host "  Il driver NVIDIA e' troppo vecchio (CUDA $major.$minor): uso la CPU. Aggiornalo per usare la GPU." -ForegroundColor Yellow }
        }
    }
    Write-Host "  modalita': $flavor"
    $want = "$pin+$flavor"
    $current = ""
    try { $current = (& $Py -c "import torch; print(torch.__version__)" 2>$null | Out-String).Trim() } catch { }
    if ($current -eq $want) {
        Write-Host "  PyTorch $want gia' installato"
    } else {
        $extra = @()
        if ($current) { $extra = @("--force-reinstall") }          # e.g. CPU -> GPU: pip would otherwise think 2.8.0 is satisfied
        Run-Py -m pip install "torch==$pin" "torchaudio==$pin" --index-url "https://download.pytorch.org/whl/$flavor" @extra
    }

    # ---- 5. libraries (PyTorch locked by constraints.txt) ------------------------------------
    Step "5/6  Librerie"
    Run-Py -m pip install -r (Join-Path $AppDir "requirements.txt") -c (Join-Path $AppDir "constraints.txt")

    # ---- 6. optional: WhisperX ---------------------------------------------------------------
    Step "6/6  Sincronizzazione automatica del testo (facoltativa)"
    $whisperx = $true
    & $Py -m pip install -r (Join-Path $AppDir "requirements-optional.txt") -c (Join-Path $AppDir "constraints.txt")
    if ($LASTEXITCODE -ne 0) {
        $whisperx = $false
        Write-Host "  Non disponibile: usa i testi .lrc (con i tempi). Il resto funziona normalmente." -ForegroundColor Yellow
    }

    # ---- verify and write the state ----------------------------------------------------------
    Step "Verifica"
    Run-Py -c "import torch, demucs, torchcrepe, sounddevice, PySide6, pyqtgraph, librosa; print('torch', torch.__version__, '| GPU:', torch.cuda.is_available())"

    @{
        version   = $rel.tag_name.TrimStart("v")
        repo      = $Repo
        torch     = $pin
        flavor    = $flavor
        deps_hash = (Get-DepsHash $AppDir)
        whisperx  = $whisperx
    } | ConvertTo-Json | Set-Content -Path $StateFile -Encoding UTF8
    if (Test-Path $AppBak) { Remove-Item -Recurse -Force $AppBak }

    Write-Host ""
    Write-Host "Installazione completata." -ForegroundColor Green
    Stop-Transcript | Out-Null
    exit 0
} catch {
    Write-Host ""
    Write-Host "ERRORE: $($_.Exception.Message)" -ForegroundColor Red
    # restore the previous app if the swap happened but something later failed
    if (-not (Test-Path $AppDir) -and (Test-Path $AppBak)) { Rename-Item $AppBak $AppDir }
    Write-Host "Dettagli in: $(Join-Path $DataDir 'install.log')"
    Stop-Transcript | Out-Null
    Read-Host "Premi Invio per chiudere"
    exit 1
}
