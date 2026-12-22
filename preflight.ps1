# AxiaLab Offline Gemma Launcher, v0.5 (Windows)
# Checks this computer, picks a model on the drive that fits safely (the graphics card
# comes first) and passes its checksum, and starts a llama.cpp server only this computer can reach.
# When the model is ready to chat, it opens the chat page in your browser.
# Licensed under the Apache License 2.0. See LICENSE.
# Run from PowerShell:  powershell -ExecutionPolicy Bypass -File .\preflight.ps1 [-DryRun] [-Ctx 4096] [-Port 8080] [-Verify] [-Think] [-NoBrowser] [-SkipVerify]
#   -Verify  check the model's checksum in full even if it passed before
#   -Think   let the model "think" before it answers (off by default: answers come sooner and are not cut short)
#   -NoBrowser  do not open a browser when the model is ready, only show the address
param(
  [switch]$DryRun,
  [int]$Ctx = 4096,
  [int]$Port = 8080,
  [switch]$Verify,
  [switch]$Think,
  [switch]$NoBrowser,
  [switch]$SkipVerify
)
$ErrorActionPreference = 'Stop'

# Oldest llama.cpp release whose "--cors-origins localhost" setting refuses requests
# from other websites, instead of only hiding the answers. See README, "Privacy and safety".
$MinBuild = 12339

$Here   = Split-Path -Parent $MyInvocation.MyCommand.Path
$Models = Join-Path $Here 'models'
if ($Ctx -gt 16384) { $Ctx = 16384 }
if ($Ctx -lt 512)   { $Ctx = 512 }
$Url = "http://127.0.0.1:$Port"

# ---------- 1. Look at the computer ----------
$arch = $env:PROCESSOR_ARCHITECTURE
if ($arch -eq 'AMD64') { $arch = 'x64' } elseif ($arch -eq 'ARM64') { $arch = 'arm64' }
$Platform = "windows-$arch"
$cs = Get-CimInstance Win32_ComputerSystem
$os = Get-CimInstance Win32_OperatingSystem
$TotalMB = [int]([math]::Floor($cs.TotalPhysicalMemory / 1MB))
$FreeMB  = [int]([math]::Floor($os.FreePhysicalMemory / 1024))   # reported in KB
$VramFreeMB = 0
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if ($smi) {
  try {
    $v = (& nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits 2>$null | Select-Object -First 1)
    if ($v) { $VramFreeMB = [int]($v.Trim()) }
  } catch { $VramFreeMB = 0 }
}

# Test hooks: let the numbers be set by hand (used for checking the logic, never needed normally)
if ($env:PF_TOTAL_MB)     { $TotalMB = [int]$env:PF_TOTAL_MB }
if ($env:PF_FREE_MB)      { $FreeMB = [int]$env:PF_FREE_MB }
if ($env:PF_VRAM_FREE_MB) { $VramFreeMB = [int]$env:PF_VRAM_FREE_MB }

# Keep room for the operating system: at least 4 GB, or a quarter of memory if that is more
$ReserveMB = [math]::Max(4096, [int][math]::Floor($TotalMB / 4))
$RamBudgetMB = [math]::Max(0, [math]::Min($TotalMB - $ReserveMB, $FreeMB))

Write-Host "Computer:        $Platform"
Write-Host "Memory:          $TotalMB MB total, $FreeMB MB free now"
Write-Host "Kept for system: $ReserveMB MB"
Write-Host "Model budget:    $RamBudgetMB MB"
if ($VramFreeMB -gt 0) { Write-Host "GPU memory free: $VramFreeMB MB" }
if ($Ctx -gt 4096) { Write-Host "Note: a context above 4096 needs extra memory, and with 12B or larger models more than this script counts." }

# ---------- 2. Look at llama.cpp ----------
$Bin    = Join-Path $Here "bin\$Platform"
$Server = Join-Path $Bin 'llama-server.exe'

# The graphics card only helps if this llama.cpp build can use it
if ($VramFreeMB -gt 0) {
  $hasCuda    = Test-Path (Join-Path $Bin 'ggml-cuda*.dll')
  $hasCudaRt  = (Test-Path (Join-Path $Bin 'cudart64_*.dll')) -or [bool]$env:CUDA_PATH
  $hasVulkan  = Test-Path (Join-Path $Bin 'ggml-vulkan*.dll')
  if ($hasCuda -and -not $hasCudaRt -and -not $hasVulkan) {
    Write-Host "Note: the CUDA build is in bin\$Platform\, but its second download (cudart) is missing,"
    Write-Host "      so the model will use system memory instead. See README, step 1."
    $VramFreeMB = 0
  } elseif (-not $hasCuda -and -not $hasVulkan) {
    Write-Host "Note: this PC has an NVIDIA card, but the llama.cpp in bin\$Platform\ is not the CUDA build,"
    Write-Host "      so the model will use system memory instead. See README, step 1."
    $VramFreeMB = 0
  }
}

# llama-server prints its version on the error stream, which Windows PowerShell
# would otherwise treat as a failure.
function Get-ServerVersionText {
  $ErrorActionPreference = 'Continue'
  try { return ((& $Server --version 2>&1 | ForEach-Object { "$_" }) -join "`n") } catch { return '' }
}

function Get-ServerHelpText {
  $ErrorActionPreference = 'Continue'
  try { return ((& $Server --help 2>&1 | ForEach-Object { "$_" }) -join "`n") } catch { return '' }
}

if (-not (Test-Path $Server)) {
  Write-Host "llama-server.exe not found in bin\$Platform\. See README, step 1."
  if (-not $DryRun) { exit 1 }
} else {
  $versionText = Get-ServerVersionText
  if (-not $versionText) {
    Write-Host ""; Write-Host "llama-server.exe is there but would not run. See README, step 1."; exit 1
  }
  $Build = 0
  if ($versionText -match '\(build (\d+)') { $Build = [int]$Matches[1] }
  elseif ($versionText -match '(?m)^version: (\d+) ') { $Build = [int]$Matches[1] }
  if ($Build -lt $MinBuild) {
    $shown = if ($Build) { $Build } else { 'unknown' }
    Write-Host ""
    Write-Host "This llama.cpp (build $shown) is too old to keep other websites in your browser away from the model."
    Write-Host "Download release b$MinBuild or newer. See README, step 1. Not starting."
    exit 1
  }
  Write-Host "llama.cpp:       build $Build"
}

# If something already answers at this address, the model could not use it, and the browser
# would open the wrong thing.
function Test-PortInUse {
  try {
    $listening = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()
    return [bool]($listening | Where-Object { $_.Port -eq $Port -and "$($_.Address)" -in '127.0.0.1', '0.0.0.0', '::' })
  } catch { return $false }
}
if (-not $DryRun -and (Test-PortInUse)) {
  Write-Host ""
  Write-Host "Something on this computer is already using $Url. Not starting."
  Write-Host "If the launcher is already running in another window, open that address in your browser."
  Write-Host "Otherwise start it again with another port, for example -Port $($Port + 1)."
  exit 1
}

# ---------- 3. Pick a model that fits and passes its check ----------
# Rough need: file size x 1.1, plus 0.5 GB, plus about 0.25 GB per 4096 tokens of context.
function Get-NeedMB([long]$sizeMB) { return [int]([math]::Floor($sizeMB * 11 / 10) + 512 + [math]::Floor($Ctx / 16)) }
# A model on the graphics card still uses ordinary memory: allow half the file size plus 1 GB.
function Get-HostMB([long]$sizeMB) { return [int]([math]::Floor($sizeMB / 2) + 1024) }

# The checksum recorded for a file in models\SHA256SUMS, or nothing.
# Notepad saves that list as SHA256SUMS.txt, so that name works too.
function Get-ExpectedSum([string]$name) {
  foreach ($listName in 'SHA256SUMS', 'SHA256SUMS.txt') {
    $sums = Join-Path $Models $listName
    if (-not (Test-Path $sums)) { continue }
    foreach ($line in Get-Content $sums) {
      $parts = $line.Trim() -split '\s+', 2
      if ($parts.Count -eq 2 -and $parts[1].TrimStart('*') -eq $name -and $parts[0] -match '^[0-9A-Fa-f]{64}$') { return $parts[0].ToLower() }
    }
  }
  return $null
}

# models\.verified remembers files whose checksum already passed: one line per file,
#   <sha256>  <size in bytes>  <last-write time, UTC ticks>  <filename>
# If the file's size and time are unchanged and the recorded checksum is still the one
# in SHA256SUMS, the slow full check is skipped. -Verify always does the full check.
$VerifiedList = Join-Path $Models '.verified'
function Test-VerifiedBefore($f, [string]$expected) {
  if ($Verify -or -not (Test-Path -LiteralPath $VerifiedList)) { return $false }
  $key = "$expected  $($f.Length)  $($f.LastWriteTimeUtc.Ticks)  $($f.Name)"
  foreach ($line in Get-Content -LiteralPath $VerifiedList) { if ($line.Trim() -eq $key) { return $true } }
  return $false
}
function Save-Verified($f, [string]$expected) {
  try {
    $keep = @()
    if (Test-Path -LiteralPath $VerifiedList) {
      $keep = @(Get-Content -LiteralPath $VerifiedList | Where-Object { $_ -and -not $_.TrimEnd().EndsWith("  $($f.Name)") })
    }
    $keep += "$expected  $($f.Length)  $($f.LastWriteTimeUtc.Ticks)  $($f.Name)"
    Set-Content -LiteralPath $VerifiedList -Value $keep -Encoding ASCII
  } catch { }   # a read-only drive just means the full check runs again next time
}

$all = @(Get-ChildItem -Path $Models -File -ErrorAction SilentlyContinue)
foreach ($f in $all) {
  if ($f.Name -notlike '._*' -and ($f.Name -like '*.gguf.*' -or $f.Extension -in '.part', '.partial', '.crdownload', '.download')) {
    Write-Host "Ignoring $($f.Name): unfinished download"
  }
}

# mmproj-* (vision) and mtp-* (draft) files are add-ons, not chat models.
# ._* files are leftovers a Mac writes on USB drives.
$files = @($all | Where-Object { $_.Extension -eq '.gguf' -and $_.Name -notlike 'mmproj-*' -and $_.Name -notlike 'mtp-*' -and $_.Name -notlike '._*' } | Sort-Object Length -Descending)
if ($files.Count -eq 0) { Write-Host ""; Write-Host "No .gguf model found in $Models. See README, step 2."; exit 1 }

# Order to try them in: first the models that fit fully on the graphics card, then the ones
# that fit in system memory, largest first in each group. A smaller model on the card is
# many times faster than a bigger one without it. A model is never split between the two.
$OnCard = @(); $InRam = @()
foreach ($f in $files) {
  $sizeMB = [long][math]::Floor($f.Length / 1MB)
  $n = Get-NeedMB $sizeMB
  $h = Get-HostMB $sizeMB
  $fitsCard = ($VramFreeMB -gt 0 -and $n -le [math]::Floor($VramFreeMB * 0.9))
  if ($fitsCard -and $h -le $FreeMB) { $OnCard += [pscustomobject]@{ File = $f; Need = $n; Mode = 'gpu' } }
  elseif ($n -le $RamBudgetMB) { $InRam += [pscustomobject]@{ File = $f; Need = $n; Mode = 'cpu' } }
  elseif ($fitsCard) { Write-Host "Skipping $($f.Name): it fits on the graphics card, but also needs about $h MB of free system memory" }
  else { Write-Host "Skipping $($f.Name): needs about $n MB" }
}

$Chosen = $null; $Mode = $null; $Need = 0; $Rejected = 0; $Damaged = @()
foreach ($c in ($OnCard + $InRam)) {
  $f = $c.File; $n = $c.Need; $m = $c.Mode

  if (-not $SkipVerify) {
    $expected = Get-ExpectedSum $f.Name
    if (-not $expected) {
      Write-Host "Skipping $($f.Name): no checksum for it in models\SHA256SUMS (README, step 3)"
      $Rejected++; continue
    }
    if (Test-VerifiedBefore $f $expected) {
      Write-Host "Checksum OK (checked on an earlier launch, file unchanged; use -Verify to check again)."
      $Chosen = $f; $Mode = $m; $Need = $n; break
    }
    Write-Host "Checking $($f.Name) (this can take a minute on a USB drive)..."
    $actual = $null
    try { $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $f.FullName).Hash } catch { $actual = $null }
    if (-not $actual) {
      Write-Host "Skipping $($f.Name): the file could not be read all the way through"
      $Rejected++; $Damaged += $f.Name; continue
    }
    if ($actual.ToLower() -ne $expected) {
      Write-Host "Skipping $($f.Name): checksum does NOT match. It may be damaged, half downloaded, or not the file you meant."
      $Rejected++; $Damaged += $f.Name; continue
    }
    Write-Host "Checksum OK."
    Save-Verified $f $expected
  }
  $Chosen = $f; $Mode = $m; $Need = $n; break
}
if (-not $Chosen) {
  Write-Host ""
  if ($Rejected -gt 0) {
    Write-Host "No model passed its check, so nothing was started. Download the skipped files again,"
    Write-Host "or fix their lines in models\SHA256SUMS (README, steps 2 and 3)."
  } else {
    Write-Host "None of the models on this drive fits safely in this computer's free memory."
    Write-Host "Close other programs and try again, or add a smaller model (see the README table)."
  }
  exit 1
}
Write-Host "Chosen model:    $($Chosen.Name) (needs about $Need MB, runs on $Mode)"
if ($Mode -eq 'gpu' -and $InRam.Count -gt 0) { Write-Host "Note: $($InRam[0].File.Name) is bigger, but it would run without the graphics card and be much slower." }
if ($Rejected -gt 0) { Write-Host "Note: $Rejected model file(s) were skipped. See above." }

# ---------- 4. Launch, for this computer only ----------
# --host 127.0.0.1          other computers cannot connect
# --cors-origins localhost  other websites open in your browser are refused
$Ngl = if ($Mode -eq 'gpu') { 999 } else { 0 }
$ServerArgs = @('-m', $Chosen.FullName, '--host', '127.0.0.1', '--port', "$Port", '--cors-origins', 'localhost', '-c', "$Ctx", '-ngl', "$Ngl")
# Thinking: Gemma 4 can spend most of an answer's length thinking out of sight, which makes
# replies slow and can cut them off. It is off unless -Think is given.
if ((Get-ServerHelpText) -match '--reasoning \[on\|off') {
  $ServerArgs += @('--reasoning', $(if ($Think) { 'on' } else { 'off' }))
} elseif (-not $Think) {
  Write-Host "Note: this llama.cpp cannot turn the model's thinking off, so some answers may be slow or cut short."
}
Write-Host ""
Write-Host "Command: $Server $($ServerArgs -join ' ')"
# Said last, and with a pause, because the server's own messages scroll everything else away.
if ($Damaged.Count -gt 0) {
  Write-Host ""
  $warn = @('**********************************************************************', '*  WARNING: this drive has a damaged model file:')
  foreach ($d in $Damaged) { $warn += "*    $d" }
  $warn += @('*  It was NOT used. Download it again when you can.', "*  Using $($Chosen.Name) instead.", '**********************************************************************')
  foreach ($w in $warn) { Write-Host $w -ForegroundColor Yellow }
}
if ($DryRun) { Write-Host "Dry run: not starting."; exit 0 }
if ($Damaged.Count -gt 0) {
  Write-Host "Starting in 5 seconds..."
  Start-Sleep -Seconds $(if ($env:PF_PAUSE) { [int]$env:PF_PAUSE } else { 5 })
}

# The server answers "Loading model" until it is ready, which can take minutes from a USB drive.
# So a small helper waits in the background, asks it once a second, and opens the browser only
# when it says it is ready. It stops by itself if the server stops, and it never stops the server.
$WhenReady = {
  param($State, [int]$Port, [string]$Url, [bool]$OpenBrowser)
  while ($State.Running) {
    $ready = $false
    try {
      $tcp = New-Object System.Net.Sockets.TcpClient
      $tcp.ReceiveTimeout = 5000
      $tcp.Connect('127.0.0.1', $Port)
      $stream = $tcp.GetStream()
      $ask = [System.Text.Encoding]::ASCII.GetBytes("GET /health HTTP/1.0`r`nHost: 127.0.0.1:$Port`r`n`r`n")
      $stream.Write($ask, 0, $ask.Length)
      $reply = (New-Object System.IO.StreamReader($stream)).ReadLine()
      $ready = ($reply -like 'HTTP/* 200*')
    } catch { $ready = $false } finally { if ($tcp) { $tcp.Close() } }
    if ($ready) { break }
    Start-Sleep -Seconds 1
  }
  if (-not $State.Running) { return }   # the server has stopped, so there is nothing to open
  [Console]::WriteLine("")
  [Console]::WriteLine(">>> The model is ready. Chat at $Url")
  if (-not $OpenBrowser) { return }
  try { Start-Process -FilePath $Url -ErrorAction Stop }
  catch { [Console]::WriteLine(">>> No browser could be opened from here. Open that address in your browser yourself.") }
}
if ($NoBrowser) {
  Write-Host "Starting. The address to open will show here when the model is ready, which can take a few minutes."
} else {
  Write-Host "Starting. Your browser will open by itself when the model is ready, which can take a few minutes."
}
Write-Host "Leave this window open while you chat. Press Ctrl+C here to stop."
$State = [hashtable]::Synchronized(@{ Running = $true })
try {
  $helper = [powershell]::Create()
  [void]$helper.AddScript($WhenReady.ToString()).AddArgument($State).AddArgument($Port).AddArgument($Url).AddArgument(-not $NoBrowser)
  [void]$helper.BeginInvoke()
} catch { Write-Host "When the model has loaded, open $Url in your browser." }
try { & $Server @ServerArgs } finally { $State.Running = $false }
exit $LASTEXITCODE
