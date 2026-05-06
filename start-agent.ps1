param([string]$ProjectRoot = "")

$ErrorActionPreference = "Stop"
$ScriptRoot = if ($ProjectRoot) { (Resolve-Path -LiteralPath $ProjectRoot).Path } else { $PSScriptRoot }
Set-Location -LiteralPath $ScriptRoot

function Stop-WithMessage($Message) {
  Write-Host ""
  Write-Host $Message -ForegroundColor Red
  Write-Host ""
  Write-Host "Please take a screenshot of this window. Press any key to close..."
  if ($env:AGENT_NONINTERACTIVE_CHECK -eq "1") { exit 1 }
  $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
  exit 1
}

function Test-Command($Name) { return [bool](Get-Command $Name -ErrorAction SilentlyContinue) }

function Refresh-Path {
  $machine = [Environment]::GetEnvironmentVariable("Path", "Machine")
  $user = [Environment]::GetEnvironmentVariable("Path", "User")
  $extra = @("$env:USERPROFILE\.local\bin", "$env:LOCALAPPDATA\Programs\nodejs", "$env:ProgramFiles\nodejs") -join ";"
  $env:Path = "$machine;$user;$extra;$env:Path"
}

function Invoke-Step($Title, [scriptblock]$Action) {
  Write-Host ""
  Write-Host "==> $Title" -ForegroundColor Cyan
  & $Action
}

function Set-BundledNodeIfAvailable {
  $nodeExe = Join-Path $ScriptRoot ".runtime\node\node.exe"
  $npmCli = Join-Path $ScriptRoot ".runtime\node\node_modules\npm\bin\npm-cli.js"
  if ((Test-Path -LiteralPath $nodeExe) -and (Test-Path -LiteralPath $npmCli)) {
    $env:AGENT_NODE_EXE = $nodeExe
    $env:AGENT_NPM_CLI = $npmCli
    $env:Path = "$(Split-Path $nodeExe);$env:Path"
    Write-Host "Bundled Node.js found." -ForegroundColor Green
    return $true
  }
  return $false
}

function Invoke-Npm($Arguments) {
  if ($env:AGENT_NODE_EXE -and $env:AGENT_NPM_CLI) { & $env:AGENT_NODE_EXE $env:AGENT_NPM_CLI @Arguments }
  else { & npm @Arguments }
}

function Ensure-Node {
  if (Set-BundledNodeIfAvailable) { return }
  if (Test-Command "node" -and Test-Command "npm") {
    $nodeVersion = (& node --version)
    $npmVersion = (& npm --version)
    Write-Host ("Node.js: {0}, npm: {1}" -f $nodeVersion, $npmVersion) -ForegroundColor Green
    return
  }
  if (Test-Command "winget") {
    Write-Host "Node.js/npm not found. Trying winget install..." -ForegroundColor Yellow
    & winget install OpenJS.NodeJS.LTS --silent --accept-package-agreements --accept-source-agreements
    Refresh-Path
  }
  if (-not (Test-Command "node") -or -not (Test-Command "npm")) {
    Start-Process "https://nodejs.org/zh-cn/download"
    Stop-WithMessage "Node.js/npm not found. Please install Node.js LTS and run start-agent.bat again."
  }
}

function Ensure-Uv {
  if (Test-Command "uv") { return }
  Write-Host "uv not found. Trying automatic install..." -ForegroundColor Yellow
  powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "irm https://astral.sh/uv/install.ps1 | iex"
  Refresh-Path
  if (-not (Test-Command "uv")) {
    Stop-WithMessage "uv install failed. Please install uv manually, then run start-agent.bat again."
  }
}

function Ensure-KimiCli {
  $localPythonHome = Join-Path $ScriptRoot ".runtime\python-3.13"
  $localPython = Join-Path $ScriptRoot ".runtime\kimi-cli\Scripts\python.exe"
  if (Test-Path -LiteralPath $localPython) {
    $pyvenvCfg = Join-Path $ScriptRoot ".runtime\kimi-cli\pyvenv.cfg"
    if ((Test-Path -LiteralPath $pyvenvCfg) -and (Test-Path -LiteralPath (Join-Path $localPythonHome "python.exe"))) {
      @("home = $localPythonHome", "implementation = CPython", "version_info = 3.13.13", "include-system-site-packages = false") | Set-Content -LiteralPath $pyvenvCfg -Encoding ASCII
    }
    $env:KIMI_PYTHON_PATH = $localPython
    Write-Host "Bundled Kimi CLI found." -ForegroundColor Green
    return
  }
  if (Test-Command "kimi") {
    $env:KIMI_CLI_PATH = (Get-Command "kimi").Source
    Write-Host "System Kimi CLI found." -ForegroundColor Green
    return
  }
  Ensure-Uv
  Write-Host "Kimi CLI not found. Trying install..." -ForegroundColor Yellow
  $env:UV_INDEX_URL = "https://pypi.tuna.tsinghua.edu.cn/simple"
  & uv tool install --python 3.13 kimi-cli
  if ($LASTEXITCODE -ne 0) {
    Remove-Item Env:\UV_INDEX_URL -ErrorAction SilentlyContinue
    & uv tool install --python 3.13 kimi-cli
  }
  Refresh-Path
  if (-not (Test-Command "kimi")) { Stop-WithMessage "Kimi CLI install failed. Please run: uv tool install --python 3.13 kimi-cli" }
  $env:KIMI_CLI_PATH = (Get-Command "kimi").Source
}

function Read-EnvValue($Path, $Key) {
  if (-not (Test-Path -LiteralPath $Path)) { return "" }
  $line = Get-Content -LiteralPath $Path | Where-Object { $_ -match "^$([regex]::Escape($Key))=" } | Select-Object -First 1
  if (-not $line) { return "" }
  return ($line -replace "^$([regex]::Escape($Key))=", "").Trim()
}

function Upsert-EnvValue($Path, $Key, $Value) {
  $lines = @()
  if (Test-Path -LiteralPath $Path) { $lines = @(Get-Content -LiteralPath $Path) }
  $found = $false
  $next = foreach ($line in $lines) {
    if ($line -match "^$([regex]::Escape($Key))=") { $found = $true; "$Key=$Value" } else { $line }
  }
  if (-not $found) { $next += "$Key=$Value" }
  Set-Content -LiteralPath $Path -Value $next -Encoding UTF8
}

function Select-MaterialFolder {
  try {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = "Select the specific graduation design materials folder. Do not select the whole user folder."
    $dialog.ShowNewFolderButton = $false
    $result = $dialog.ShowDialog()
    if ($result -eq [System.Windows.Forms.DialogResult]::OK -and $dialog.SelectedPath) { return $dialog.SelectedPath }
  } catch {
    Write-Host "Folder picker unavailable. Falling back to command-line input." -ForegroundColor Yellow
  }
  Write-Host ""
  Write-Host "Enter the absolute path of the specific materials folder, for example D:\BaiduNetdiskDownload\1\project-materials." -ForegroundColor Yellow
  return (Read-Host "MATERIAL_ROOT").Trim('"').Trim()
}

function Normalize-PathForCompare($PathValue) {
  if (-not $PathValue) { return "" }
  try { return ([System.IO.Path]::GetFullPath($PathValue).TrimEnd('\','/')).ToLowerInvariant() }
  catch { return ($PathValue.TrimEnd('\','/')).ToLowerInvariant() }
}

function Test-MaterialRootSafety($PathValue) {
  if (-not $PathValue -or -not (Test-Path -LiteralPath $PathValue -PathType Container)) {
    return [pscustomobject]@{ Safe = $false; Reason = "Material path does not exist or is not a folder." }
  }
  $resolved = (Resolve-Path -LiteralPath $PathValue).Path
  $normalized = Normalize-PathForCompare $resolved
  $driveRoot = Normalize-PathForCompare ([System.IO.Path]::GetPathRoot($resolved))
  $userHome = Normalize-PathForCompare $env:USERPROFILE
  $usersRoot = Normalize-PathForCompare (Join-Path ([System.IO.Path]::GetPathRoot($resolved)) "Users")
  $documents = Normalize-PathForCompare (Join-Path $env:USERPROFILE "Documents")
  $projectParent = Normalize-PathForCompare (Split-Path $ScriptRoot -Parent)
  $blocked = @($driveRoot, $usersRoot, $userHome, $documents, $projectParent, (Normalize-PathForCompare "C:\Windows"), (Normalize-PathForCompare "C:\Program Files"), (Normalize-PathForCompare "C:\Program Files (x86)")) | Where-Object { $_ }
  if ($blocked -contains $normalized) {
    return [pscustomobject]@{ Safe = $false; Reason = "Current material path is too large or unsafe. Please select a specific graduation design materials folder, not C:\Users\weiku or a whole user/system folder." }
  }

  $maxFiles = 5000
  $seen = 0
  $skipNames = @("node_modules","dist",".git",".runtime","AppData","Application Data","Local Settings","OneDriveTemp","npm-cache","Cache","Temp","Windows","Program Files","Program Files (x86)","System Volume Information")
  $queue = New-Object System.Collections.Generic.Queue[string]
  $visited = New-Object 'System.Collections.Generic.HashSet[string]'
  $queue.Enqueue($resolved)
  while ($queue.Count -gt 0 -and $seen -le $maxFiles) {
    $dir = $queue.Dequeue()
    try {
      $real = Normalize-PathForCompare ((Resolve-Path -LiteralPath $dir).Path)
      if (-not $visited.Add($real)) { continue }
      foreach ($entry in Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue) {
        if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($entry.PSIsContainer) {
          if ($skipNames -contains $entry.Name) { continue }
          $queue.Enqueue($entry.FullName)
        } else {
          $seen += 1
          if ($seen -gt $maxFiles) { break }
        }
      }
    } catch { continue }
  }
  if ($seen -gt $maxFiles) {
    return [pscustomobject]@{ Safe = $false; Reason = "Current material path has too many files. Please select a more specific materials folder." }
  }
  return [pscustomobject]@{ Safe = $true; Reason = "" }
}

function Ensure-SafeMaterialRoot($InitialPath) {
  $materialRoot = $InitialPath
  while ($true) {
    $check = Test-MaterialRootSafety $materialRoot
    if ($check.Safe) { return (Resolve-Path -LiteralPath $materialRoot).Path }
    if ($materialRoot) {
      Write-Host ""
      Write-Host $check.Reason -ForegroundColor Yellow
      Write-Host "Do not choose C:\Users\weiku. Choose the exact folder that contains the graduation design materials." -ForegroundColor Yellow
      Write-Host "Current path: $materialRoot" -ForegroundColor Yellow
    }
    if ($env:AGENT_NONINTERACTIVE_CHECK -eq "1") { Stop-WithMessage $check.Reason }
    $materialRoot = Select-MaterialFolder
    if (-not $materialRoot) { Stop-WithMessage "No valid material folder selected." }
  }
}

function Read-KimiApiKey {
  try {
    Add-Type -AssemblyName Microsoft.VisualBasic
    return ([Microsoft.VisualBasic.Interaction]::InputBox("Enter Kimi Coding Plan Key. It will only be saved to local .env.local.", "Configure Kimi API Key", "")).Trim()
  } catch {
    return (Read-Host "Enter Kimi API Key").Trim()
  }
}

function Ensure-EnvConfig {
  $envFile = Join-Path $ScriptRoot ".env.local"
  $envExample = Join-Path $ScriptRoot ".env.local.example"
  if (-not (Test-Path -LiteralPath $envFile)) {
    if (Test-Path -LiteralPath $envExample) { Copy-Item -LiteralPath $envExample -Destination $envFile }
    else { New-Item -ItemType File -Path $envFile -Force | Out-Null }
    Write-Host ".env.local created." -ForegroundColor Green
  }
  $kimiKey = Read-EnvValue $envFile "KIMI_API_KEY"
  if (-not $kimiKey -or $kimiKey -eq "paste-your-kimi-api-key-here") { $kimiKey = Read-KimiApiKey }
  if (-not $kimiKey) { Stop-WithMessage "KIMI_API_KEY is not configured." }
  Upsert-EnvValue $envFile "KIMI_API_KEY" $kimiKey
  Upsert-EnvValue $envFile "KIMI_BASE_URL" "https://api.kimi.com/coding/v1"
  Upsert-EnvValue $envFile "KIMI_MODEL" "kimi-for-coding"

  $materialRoot = Read-EnvValue $envFile "MATERIAL_ROOT"
  if (-not $materialRoot -or -not (Test-Path -LiteralPath $materialRoot -PathType Container)) {
    if ($materialRoot) { Write-Host "Current MATERIAL_ROOT is unavailable: $materialRoot" -ForegroundColor Yellow }
    else { Write-Host "MATERIAL_ROOT is not configured." -ForegroundColor Yellow }
    $materialRoot = Select-MaterialFolder
  }
  $materialRoot = Ensure-SafeMaterialRoot $materialRoot
  Upsert-EnvValue $envFile "MATERIAL_ROOT" $materialRoot
  $env:KIMI_API_KEY = $kimiKey
  $env:KIMI_BASE_URL = "https://api.kimi.com/coding/v1"
  $env:KIMI_MODEL = "kimi-for-coding"
  $env:MATERIAL_ROOT = $materialRoot
  Write-Host "Kimi API Key: configured" -ForegroundColor Green
  Write-Host "Kimi Base URL: https://api.kimi.com/coding/v1" -ForegroundColor Green
  Write-Host "Kimi Model: kimi-for-coding" -ForegroundColor Green
  Write-Host "Materials folder: $materialRoot" -ForegroundColor Green
}

function Install-NodePackages {
  if (Test-Path -LiteralPath "node_modules") { Write-Host "node_modules exists, skipping npm install." -ForegroundColor Green; return }
  if (Test-Path -LiteralPath "package-lock.json") { Invoke-Npm @("ci") } else { Invoke-Npm @("install") }
  if ($LASTEXITCODE -ne 0) { Stop-WithMessage "npm install failed. Check network or run npm install manually." }
}

function Open-IfAlreadyRunning {
  try {
    $health = Invoke-WebRequest -Uri "http://127.0.0.1:5173/api/health" -UseBasicParsing -TimeoutSec 1
    $json = $health.Content | ConvertFrom-Json
    if ($json.app -eq "graduation-exhibition-guide-agent") {
      Start-Process "http://127.0.0.1:5173"
      Write-Host "Server already running on 5173; browser opened." -ForegroundColor Green
      exit 0
    }
  } catch {}
}

Write-Host "Graduation exhibition desktop guide agent - one click start" -ForegroundColor Green
Write-Host "Checking Node, npm, Kimi CLI, material path, KB build, frontend build, and local port." -ForegroundColor DarkGray

try {
  Refresh-Path
  Invoke-Step "Check Node.js/npm" { Ensure-Node }
  Invoke-Step "Check official Kimi CLI" { Ensure-KimiCli }
  Invoke-Step "Check .env.local, Kimi config, and material path" { Ensure-EnvConfig }
  Invoke-Step "Install npm dependencies" { Install-NodePackages }
  Invoke-Step "Check duplicate server" { Open-IfAlreadyRunning }
  Invoke-Step "Validate Kimi CLI" {
    Invoke-Npm @("run", "validate:kimi")
    if ($LASTEXITCODE -ne 0) { Stop-WithMessage "Kimi CLI validation failed. Check API Key, network, and Kimi Coding Plan permission." }
  }
  Invoke-Step "Build KB, build frontend, and start server" {
    Invoke-Npm @("start")
    if ($LASTEXITCODE -ne 0) { Stop-WithMessage "Startup failed. Please send a screenshot of this window to the maintainer." }
  }
} catch {
  Stop-WithMessage $_.Exception.Message
}
