# =========================
# CONFIG (EDIT THESE)
# =========================

$servers = @(

    @{
        Server = "xxx.database.windows.net"
        Database = "xxx"
    },

    @{
        Server = "xxx.database.windows.net"
        Database = "xxx"
    }
)

$root = "C:\SQLBackups"
$timeoutSeconds = 43200  # 12 hours


# =========================
# SETUP
# =========================

$runDate = Get-Date -Format "yyyy-MM-dd"

$websiteRoot = Join-Path $root "Website\runs"
$websiteDir = Join-Path $websiteRoot $runDate
$logMainFile = Join-Path $websiteDir "script.log"
$statusFile = Join-Path $websiteDir "status.json"
$runsFile = Join-Path $websiteRoot "runs.json"
$backupDir = Join-Path $root "Backups\$runDate"

New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
New-Item -ItemType Directory -Path $websiteDir -Force | Out-Null


# =========================
# LOG FUNCTION
# =========================

function Write-Log {
    param ($message)

    $time = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$time|purple|script|$message" | Add-Content $logMainFile
}


# =========================
# RUNS.JSON UPDATE
# =========================

if (!(Test-Path $runsFile)) {
    @() | ConvertTo-Json | Set-Content $runsFile
}

$runsRaw = Get-Content $runsFile -Raw

if ([string]::IsNullOrWhiteSpace($runsRaw)) {
    $runs = @()
}
else {
    $runs = $runsRaw | ConvertFrom-Json
}

# Always force array
$runs = @($runs)

# Add newest run to top
if ($runs -notcontains $runDate) {
    $runs = @($runDate) + $runs
}

$runs | ConvertTo-Json | Set-Content $runsFile


# =========================
# STATUS.JSON INIT
# =========================

if (!(Test-Path $statusFile)) {
    @{} | ConvertTo-Json -Depth 10 | Set-Content $statusFile
}


# =========================
# STATUS HELPERS
# =========================

function Get-StatusObject {

    if (Test-Path $statusFile) {

        $raw = Get-Content $statusFile -Raw

        if ([string]::IsNullOrWhiteSpace($raw)) {
            return @{}
        }

        return $raw | ConvertFrom-Json
    }

    return @{}
}

function Save-StatusObject($obj) {

    $obj | ConvertTo-Json -Depth 10 | Set-Content $statusFile
}

function Update-Status {

    param ($db, $server, $field, $value)

    $json = Get-StatusObject

    # Create DB object if missing
    if (-not ($json.PSObject.Properties.Name -contains $db)) {

        $dbObject = [PSCustomObject]@{
            server           = $server
            exportStarted    = "incomplete"
            exportCompleted  = "incomplete"
            clearedFromLocal = "incomplete"
        }

        $json | Add-Member `
            -MemberType NoteProperty `
            -Name $db `
            -Value $dbObject
    }

    # Update field
    $json.$db.$field = $value

    Save-StatusObject $json
}


# =========================
# MAIN LOOP
# =========================

foreach ($item in $servers) {

    $server = $item.Server
    $db = $item.Database
    $dbKey = "$($server.Split('.')[0])-$db"

    Write-Log "Starting export for $db on $server"

    # Get auth
    $authFile = Join-Path $root "Auth\$dbKey.xml"
    $credential = Import-Clixml $authFile
    $sqlUsername = $credential.UserName
    $sqlPassword = $credential.GetNetworkCredential().Password

    # Immediately create/update DB entry
    Update-Status `
        $dbKey `
        $server `
        "exportStarted" `
        (Get-Date -Format "yyyy-MM-dd HH:mm:ss")

    $bacpacFile = Join-Path $backupDir "$dbKey.bacpac"

    $sqlPackagePath = "C:\Users\LaylaSaunders\AppData\Local\Microsoft\WinGet\Packages\Microsoft.SqlPackage_Microsoft.Winget.Source_8wekyb3d8bbwe\sqlpackage.exe"

    $arguments = @(
        "/Action:Export"
        "/SourceServerName:$server"
        "/SourceDatabaseName:$db"
        "/TargetFile:$bacpacFile"
        "/SourceUser:$sqlUsername"
        "/SourcePassword:$sqlPassword"
    )

    Write-Log "Using Service Principal authentication for $server / $db"

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = New-Object System.Diagnostics.ProcessStartInfo

    $process.StartInfo.FileName = $sqlPackagePath
    $process.StartInfo.Arguments = $arguments -join " "
    $process.StartInfo.RedirectStandardOutput = $true
    $process.StartInfo.RedirectStandardError = $true
    $process.StartInfo.UseShellExecute = $false
    $process.StartInfo.CreateNoWindow = $true

    $process.Start() | Out-Null

    $startTime = Get-Date
    $timedOut = $false

    while (-not $process.HasExited) {

        Start-Sleep -Milliseconds 500

        # ---- STREAM OUTPUT LIVE (SAFE) ----
        while (-not $process.StandardOutput.EndOfStream) {
            $line = $process.StandardOutput.ReadLine()
            if ($line) {
                "$((Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))|green|sqlpackage|$line" |
                    Add-Content $logMainFile
            }
        }

        while (-not $process.StandardError.EndOfStream) {
            $line = $process.StandardError.ReadLine()
            if ($line) {
                "$((Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))|red|sqlpackage|$line" |
                    Add-Content $logMainFile
            }
        }

        # ---- TIMEOUT CHECK ----
        if (((Get-Date) - $startTime).TotalSeconds -ge $timeoutSeconds) {

            Write-Log "TIMEOUT: $db exceeded limit"

            try { $process.Kill() } catch {}

            $timedOut = $true
            break
        }
    }

    $process.WaitForExit()
    $exitCode = $process.ExitCode

    # IMPORTANT: wait for clean exit if still running statefully
    if (-not $process.HasExited) {
        $process.WaitForExit()
    }

    $exitCode = if ($process -and $process.HasExited) { $process.ExitCode } else { 1 }

    # =========================
    # FINAL STATUS DECISION
    # =========================

    if ($timedOut) {

        Update-Status $dbKey $server "exportCompleted" "failed"

    }
    elseif ($exitCode -eq 0) {

        Write-Log "SUCCESS: $db exported"

        Update-Status $dbKey $server "exportCompleted" (Get-Date -Format "yyyy-MM-dd HH:mm:ss")

    }
    else {

        Write-Log "FAILED: $db (exit code $exitCode)"

        Update-Status $dbKey $server "exportCompleted" "failed"
    }

}


# =========================
# RETENTION CLEANUP (FIXED ORDER)
# =========================

Write-Log "Starting retention cleanup"

$now = Get-Date

$keepRuns = 0..27 | ForEach-Object {
    $now.AddDays(-$_).ToString("yyyy-MM-dd")
}

$backupRoot = Join-Path $root "Backups"

$folders = Get-ChildItem $backupRoot -Directory -ErrorAction SilentlyContinue

Write-Log "RETENTION: folders found = $($folders.Count)"

foreach ($folder in $folders) {

    $folderName = $folder.Name

    if ($keepRuns -notcontains $folderName) {

        Write-Log "RETENTION: Removing backup folder $folderName"

        Remove-Item $folder.FullName -Recurse -Force

        $statusFile = Join-Path $websiteRoot "$folderName\status.json"

        if (Test-Path $statusFile) {

            $status = Get-Content $statusFile -Raw | ConvertFrom-Json
            $changed = $false

            foreach ($db in $status.PSObject.Properties.Name) {

                if ($status.$db.clearedFromLocal -ne "removed") {
                    $status.$db.clearedFromLocal = "removed"
                    $changed = $true
                }
            }

            if ($changed) {
                $status | ConvertTo-Json -Depth 10 | Set-Content $statusFile -Force
                Write-Log "RETENTION: Updated status.json for $folderName"
            }
        }
    }
}

Write-Log "Retention cleanup complete"

Write-Log "All done! See you next week"