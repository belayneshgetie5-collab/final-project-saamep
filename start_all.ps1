[CmdletBinding()]
param(
  [int]$BackendWaitSeconds = 75
)

$ErrorActionPreference = 'Stop'
$projectRoot = $PSScriptRoot
$backendRoot = Join-Path $projectRoot 'backend'
$frontendRoot = Join-Path $projectRoot 'frontend'
$backendEnvPath = Join-Path $backendRoot '.env'
$backendExamplePath = Join-Path $backendRoot '.env.example'
$backendPort = 3000
$frontendPort = 8080
$healthUrl = "http://127.0.0.1:$backendPort/health"

function Read-EnvValue {
  param([string]$Name)

  if (-not (Test-Path -LiteralPath $backendEnvPath)) {
    return $null
  }
  $entry = Get-Content -LiteralPath $backendEnvPath |
    Where-Object { $_ -match ('^\s*' + [regex]::Escape($Name) + '\s*=') } |
    Select-Object -First 1
  if (-not $entry) {
    return $null
  }
  $value = ($entry -split '=', 2)[1].Trim()
  if ($value.Length -ge 2 -and
      (($value.StartsWith('"') -and $value.EndsWith('"')) -or
       ($value.StartsWith("'") -and $value.EndsWith("'")))) {
    return $value.Substring(1, $value.Length - 2)
  }
  return $value
}

function Test-PortListening {
  param([int]$Port)

  return [bool](Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue |
    Select-Object -First 1)
}

function Get-HttpStatusCode {
  param([string]$Url)

  $request = [System.Net.HttpWebRequest]::Create($Url)
  $request.Proxy = $null
  $request.Timeout = 7000
  try {
    $response = $request.GetResponse()
    try {
      return [int]$response.StatusCode
    } finally {
      $response.Close()
    }
  } catch [System.Net.WebException] {
    $response = $_.Exception.Response
    if ($response -is [System.Net.HttpWebResponse]) {
      try {
        return [int]$response.StatusCode
      } finally {
        $response.Close()
      }
    }
    return 0
  }
}

if (-not (Test-Path -LiteralPath $backendEnvPath)) {
  if (-not (Test-Path -LiteralPath $backendExamplePath)) {
    throw 'backend/.env.example is missing; cannot scaffold backend/.env.'
  }
  Copy-Item -LiteralPath $backendExamplePath -Destination $backendEnvPath
  Write-Warning 'Created backend/.env from the example. Replace the Supabase placeholders to enable live data.'
}

Write-Host 'Database: Supabase PostgreSQL (no local PostgreSQL service is required).'
$supabaseUrl = Read-EnvValue 'SUPABASE_URL'
$supabaseKey = Read-EnvValue 'SUPABASE_SERVICE_ROLE_KEY'
$databaseConfigured = $supabaseUrl -and
  $supabaseUrl -ne 'https://your-project.supabase.co' -and
  $supabaseKey -and
  $supabaseKey -ne 'replace-with-your-local-service-role-key'
if (-not $databaseConfigured) {
  Write-Warning 'Supabase credentials in backend/.env are placeholders or incomplete. The API will start, but /health will not pass until configured.'
}

Write-Host 'No automatic SQL migration or seed was run. Applying the project-owner migrations/seed without a configured PostgreSQL connection is unsafe.'

$npm = Get-Command npm.cmd -ErrorAction SilentlyContinue
if (-not $npm) {
  throw 'npm.cmd was not found. Install Node.js 20 and add it to PATH.'
}
$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutter) {
  throw 'flutter was not found. Add the Flutter SDK bin directory to PATH.'
}

$backendModules = Join-Path $backendRoot 'node_modules'
if (-not (Test-Path -LiteralPath $backendModules)) {
  Write-Host 'Backend dependencies are missing; running npm install.'
  Push-Location $backendRoot
  try {
    & $npm.Source install
    if ($LASTEXITCODE -ne 0) {
      throw "npm install failed with exit code $LASTEXITCODE."
    }
  } finally {
    Pop-Location
  }
} else {
  Write-Host 'Backend dependencies already exist; skipping npm install.'
}

if (-not (Test-PortListening $backendPort)) {
  $escapedBackendRoot = $backendRoot.Replace("'", "''")
  $backendCommand = "`$Host.UI.RawUI.WindowTitle = 'SAAMEP Backend API'; Set-Location -LiteralPath '$escapedBackendRoot'; npm.cmd run start"
  Start-Process -FilePath 'powershell.exe' -ArgumentList @(
    '-NoProfile',
    '-ExecutionPolicy',
    'Bypass',
    '-NoExit',
    '-Command',
    $backendCommand
  ) | Out-Null
  Write-Host "Started backend in a separate window; waiting for $healthUrl."
} else {
  Write-Host "Port $backendPort is already listening; checking the existing backend."
}

$backendHealthy = $false
$deadline = (Get-Date).AddSeconds($BackendWaitSeconds)
do {
  $statusCode = Get-HttpStatusCode $healthUrl
  if ($statusCode -eq 200) {
    $backendHealthy = $true
    Write-Host "Backend and database are healthy: $healthUrl"
    break
  }
  if ($statusCode -eq 503) {
    Write-Warning 'Backend is responding, but its Supabase database health check failed.'
    break
  }
  if ($statusCode -ge 400) {
    Write-Warning "Backend health check returned HTTP $statusCode."
    break
  }
  Start-Sleep -Seconds 2
} while ((Get-Date) -lt $deadline)

if (-not $backendHealthy -and $statusCode -eq 0) {
  Write-Warning "Backend did not become ready within $BackendWaitSeconds seconds."
}

if (Test-PortListening $frontendPort) {
  throw "Port $frontendPort is already listening. Stop the existing web server before launching Chrome."
}

$firebaseDefineNames = @(
  'SAAMEP_FIREBASE_API_KEY',
  'SAAMEP_FIREBASE_APP_ID',
  'SAAMEP_FIREBASE_MESSAGING_SENDER_ID',
  'SAAMEP_FIREBASE_PROJECT_ID',
  'SAAMEP_FIREBASE_AUTH_DOMAIN',
  'SAAMEP_FIREBASE_STORAGE_BUCKET'
)
$flutterArguments = @(
  'run',
  '-d',
  'chrome',
  '--web-port=8080',
  '--dart-define=API_BASE_URL=http://localhost:3000',
  '--dart-define=SAAMEP_DEMO_ON_BACKEND_FAILURE=true'
)
$firebaseCoreValues = @{}
foreach ($name in $firebaseDefineNames) {
  $value = [Environment]::GetEnvironmentVariable($name)
  if (-not $value) {
    $value = Read-EnvValue $name
  }
  if ($value) {
    $flutterArguments += "--dart-define=$name=$value"
    if ($name -in @(
      'SAAMEP_FIREBASE_API_KEY',
      'SAAMEP_FIREBASE_APP_ID',
      'SAAMEP_FIREBASE_MESSAGING_SENDER_ID',
      'SAAMEP_FIREBASE_PROJECT_ID'
    )) {
      $firebaseCoreValues[$name] = $true
    }
  }
}

if ($firebaseCoreValues.Count -lt 4) {
  Write-Warning 'Firebase Web configuration is incomplete. Flutter will use local Demo Mode.'
} elseif (-not $backendHealthy) {
  Write-Warning 'Backend/database is offline. Flutter will fall back to local Demo Mode.'
} else {
  Write-Host 'Firebase Web configuration is available; Flutter will connect to the live backend.'
}

$escapedFrontendRoot = $frontendRoot.Replace("'", "''")
$escapedFlutterPath = $flutter.Source.Replace("'", "''")
$quotedFlutterArguments = ($flutterArguments | ForEach-Object {
  "'" + $_.Replace("'", "''") + "'"
}) -join ' '
$flutterCommand = "`$Host.UI.RawUI.WindowTitle = 'SAAMEP Flutter Web'; Set-Location -LiteralPath '$escapedFrontendRoot'; & '$escapedFlutterPath' $quotedFlutterArguments"
Start-Process -FilePath 'powershell.exe' -ArgumentList @(
  '-NoProfile',
  '-ExecutionPolicy',
  'Bypass',
  '-NoExit',
  '-Command',
  $flutterCommand
) | Out-Null

Write-Host 'Flutter Web is starting at http://localhost:8080.'
Write-Host 'Close the titled Backend and Flutter windows to stop the stack.'
