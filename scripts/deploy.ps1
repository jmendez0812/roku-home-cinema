<#
Builds the app and installs it on the TV named in .env.

  .\deploy              build and install
  .\deploy -Logs        build, install, then show the TV's log (Ctrl+C to stop)
  .\deploy -LogsOnly    show the log without installing
  .\deploy -BuildOnly   only create dist\home-cinema.zip
#>
[CmdletBinding()]
param(
    [switch]$Logs,
    [switch]$LogsOnly,
    [switch]$BuildOnly,
    [string]$EnvFile
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$zipPath = Join-Path $root 'dist\home-cinema.zip'
if (-not $EnvFile) { $EnvFile = Join-Path $root '.env' }

# Only these go to the TV. Scripts, docs and .env are never packaged.
$appItems = @('manifest', 'source', 'components', 'images', 'sounds')
# Made by .\entrance. Without it, the app opens with only its logo.
if (Test-Path -LiteralPath (Join-Path $root 'videos\entrance.mp4')) { $appItems += 'videos' }

function Read-TvSettings {
    if (-not (Test-Path -LiteralPath $EnvFile)) {
        throw 'No .env file found. Copy .env.example to .env and fill it in.'
    }
    $values = @{}
    foreach ($line in [IO.File]::ReadAllLines($EnvFile)) {
        if ($line -match '^\s*([A-Z_]+)\s*=(.*)$') { $values[$Matches[1]] = $Matches[2].Trim() }
    }
    $address = $null
    if (-not [Net.IPAddress]::TryParse([string]$values.ROKU_IP, [ref]$address)) {
        throw 'ROKU_IP in .env is missing or is not an IP address.'
    }
    return $values
}

function Connect-Tv([string]$Ip, [int]$Port) {
    $client = New-Object Net.Sockets.TcpClient
    try {
        if ($client.ConnectAsync($Ip, $Port).Wait(4000)) { return $client }
    } catch { }
    $client.Dispose()
    throw "Can't reach the TV at ${Ip}:$Port. Check that it is on, on the same network, in developer mode, and that its IP hasn't changed."
}

function New-AppZip {
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    New-Item -ItemType Directory -Force (Split-Path $zipPath) | Out-Null
    if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Confirm:$false }

    $zip = [IO.Compression.ZipFile]::Open($zipPath, 'Create')
    try {
        foreach ($item in $appItems) {
            $path = Join-Path $root $item
            if (-not (Test-Path -LiteralPath $path)) { throw "Missing from the project: $item" }
            foreach ($file in Get-ChildItem -LiteralPath $path -Recurse -File) {
                # Roku needs forward slashes; Compress-Archive in Windows PowerShell can write backslashes.
                $name = $file.FullName.Substring($root.Length + 1).Replace('\', '/')
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $name)
            }
        }
    } finally { $zip.Dispose() }
    Write-Host ("Built dist\home-cinema.zip ({0:N0} KB)" -f ((Get-Item -LiteralPath $zipPath).Length / 1KB))
}

function Install-App($Tv) {
    if (-not $Tv.ROKU_PASSWORD) { throw 'ROKU_PASSWORD in .env is empty. Add the password you set in developer mode.' }
    (Connect-Tv $Tv.ROKU_IP 80).Dispose()

    # The password goes to curl through stdin so it never appears in the process list.
    $secret = $Tv.ROKU_PASSWORD.Replace('\', '\\').Replace('"', '\"')
    $OutputEncoding = New-Object Text.UTF8Encoding $false
    $curl = Join-Path $env:SystemRoot 'System32\curl.exe'

    Write-Host "Installing on $($Tv.ROKU_IP)..."
    Push-Location (Split-Path $zipPath)
    try {
        $reply = "user = `"rokudev:$secret`"" | & $curl -q --config - --digest --silent --show-error --noproxy '*' `
            --connect-timeout 5 --max-time 120 --form 'mysubmit=Install' --form 'archive=@home-cinema.zip' `
            --write-out '\nHTTP_STATUS=%{http_code}' "http://$($Tv.ROKU_IP)/plugin_install"
        $curlExit = $LASTEXITCODE
    } finally { Pop-Location }

    $text = $reply -join "`n"
    $status = if ($text -match 'HTTP_STATUS=(\d+)\s*$') { $Matches[1] } else { 'none' }

    if ($status -eq '401') { throw 'The TV rejected the password. Check ROKU_PASSWORD in .env.' }
    if ($text -match 'Install Failure[^<"''\\\r\n]*') { throw "$($Matches[0]) Run .\deploy -Logs to see the cause." }
    if ($curlExit -ne 0) { throw "Upload failed (curl exit code $curlExit)." }
    if ($text -match 'Identical to previous version') {
        Write-Host 'This exact version is already installed. Open it from the TV home screen.' -ForegroundColor Yellow
    } elseif ($status -eq '200' -and $text -match 'Install Success') {
        Write-Host 'Installed. The app should now be open on the TV.' -ForegroundColor Green
    } else {
        throw "The TV gave an unexpected reply (HTTP $status), so the install is not confirmed."
    }
}

function Show-Log($Client) {
    Write-Host 'Showing the TV log. Press Ctrl+C to stop.' -ForegroundColor Cyan
    $stream = $Client.GetStream()
    $buffer = New-Object byte[] 4096
    $chars = New-Object char[] 4097
    $decoder = [Text.Encoding]::UTF8.GetDecoder()
    while ($true) {
        # Short waits keep Ctrl+C responsive.
        if (-not $stream.DataAvailable) {
            if ($Client.Client.Poll(0, 'SelectRead') -and $Client.Available -eq 0) { break }
            Start-Sleep -Milliseconds 100
            continue
        }
        $count = $stream.Read($buffer, 0, $buffer.Length)
        $length = $decoder.GetChars($buffer, 0, $count, $chars, 0)
        Write-Host (New-Object string ($chars, 0, $length)) -NoNewline
    }
    Write-Host "`nThe TV closed the log connection. Close any other log window and try again."
}

$logClient = $null
try {
    if (-not $LogsOnly) { New-AppZip }
    if (-not $BuildOnly) {
        $tv = Read-TvSettings
        # Connect before installing so startup errors are captured.
        if ($Logs -or $LogsOnly) { $logClient = Connect-Tv $tv.ROKU_IP 8085 }
        if (-not $LogsOnly) {
            try { Install-App $tv }
            catch {
                if (-not $logClient) { throw }
                Write-Host $_.Exception.Message -ForegroundColor Red
            }
        }
        if ($logClient) { Show-Log $logClient }
    }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
} finally {
    if ($logClient) { $logClient.Dispose() }
}
