# Enumerate all available (ready) drives on the machine
$searchPaths = [System.IO.DriveInfo]::GetDrives() |
    Where-Object { $_.IsReady } |
    ForEach-Object { $_.RootDirectory.FullName }

$keyword = "<FILE_NAME_GOES_HERE>"

$results = [System.Collections.Generic.List[string]]::new()

Write-Output "`nStarting search at $(Get-Date)"
Write-Output "Keyword: '$keyword'"
Write-Output "Drives : $($searchPaths -join ', ')"
Write-Output ("=" * 60)

# ─────────────────────────────────────────────
# 1. FILE SYSTEM SEARCH
# ─────────────────────────────────────────────
Write-Output "`n[*] Scanning file system..."

$fsMatches = [System.Collections.Generic.List[string]]::new()

foreach ($searchPath in $searchPaths) {
    Write-Output "    -> Scanning $searchPath"
    Get-ChildItem -Path $searchPath -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -like "*$keyword*") {
            $fsMatches.Add($_.FullName)
        }
    }
}

if ($fsMatches.Count -gt 0) {
    $results.Add("`n[FILE SYSTEM MATCHES]")
    foreach ($match in $fsMatches) {
        $results.Add("  Found: $match")
    }
} else {
    $results.Add("`n[FILE SYSTEM MATCHES]`n  No matches found.")
}

# ─────────────────────────────────────────────
# 2. RUNNING PROCESSES
# ─────────────────────────────────────────────
Write-Output "[*] Scanning running processes..."

$procMatches = [System.Collections.Generic.List[string]]::new()

Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -like "*$keyword*" -or $_.Path -like "*$keyword*"
} | ForEach-Object {
    $procMatches.Add("  PID: $($_.Id) | Name: $($_.Name) | Path: $($_.Path)")
}

if ($procMatches.Count -gt 0) {
    $results.Add("`n[RUNNING PROCESS MATCHES]")
    $results.AddRange($procMatches)
} else {
    $results.Add("`n[RUNNING PROCESS MATCHES]`n  No matches found.")
}

# ─────────────────────────────────────────────
# 3. SCHEDULED TASKS
# ─────────────────────────────────────────────
Write-Output "[*] Scanning scheduled tasks..."

$taskMatches = [System.Collections.Generic.List[string]]::new()

Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
    $_.TaskName -like "*$keyword*" -or
    $_.TaskPath -like "*$keyword*" -or
    ($_.Actions | Where-Object { $_.Execute -like "*$keyword*" -or $_.Arguments -like "*$keyword*" })
} | ForEach-Object {
    $action = ($_.Actions | Select-Object -First 1)
    $taskMatches.Add("  Task: $($_.TaskPath)$($_.TaskName) | Execute: $($action.Execute) $($action.Arguments) | State: $($_.State)")
}

if ($taskMatches.Count -gt 0) {
    $results.Add("`n[SCHEDULED TASK MATCHES]")
    $results.AddRange($taskMatches)
} else {
    $results.Add("`n[SCHEDULED TASK MATCHES]`n  No matches found.")
}

# ─────────────────────────────────────────────
# 4. REGISTRY PERSISTENCE CHECKS
# ─────────────────────────────────────────────
Write-Output "[*] Scanning registry for persistence..."

$registryPaths = @(
    "HKLM:\SOFTWARE",
    "HKCU:\SOFTWARE",
    "HKLM:\SOFTWARE\Classes\Applications",
    "HKLM:\SOFTWARE\Clients\StartMenuInternet",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
    "HKLM:\SOFTWARE\WOW6432Node",
    "HKCU:\SOFTWARE\WOW6432Node",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Start",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Start",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnceEx",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnceEx",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunServicesOnce",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunServices",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders",
    "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon",
    "HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Winlogon",
    "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Image File Execution Options",
    "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SilentProcessExit",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\SilentProcessExit",
    "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Windows",
    "HKLM:\SOFTWARE\Microsoft\Active Setup\Installed Components",
    "HKLM:\SYSTEM\CurrentControlSet\Services",
    "HKLM:\SOFTWARE\Policies\Google\Chrome\ExtensionInstallForcelist",
    "HKLM:\SOFTWARE\Policies\Microsoft\Edge\ExtensionInstallForcelist"
)

$currentSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$hkcuPaths  = $registryPaths | Where-Object { $_ -like "HKCU:\*" }

Get-ChildItem -Path "Registry::HKEY_USERS" -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -notlike "*_Classes" -and $_.PSChildName -ne $currentSid } | ForEach-Object {
    $sid = $_.PSChildName
    foreach ($p in $hkcuPaths) {
        $registryPaths += $p -replace '^HKCU:\\', "Registry::HKEY_USERS\$sid\"
    }
}

$regMatches = [System.Collections.Generic.List[string]]::new()

foreach ($regPath in $registryPaths) {
    $key = Get-Item -Path $regPath -ErrorAction SilentlyContinue
    if (-not $key) { continue }

    foreach ($valueName in $key.GetValueNames()) {
        $valueData = $key.GetValue($valueName)
        if ($valueName -like "*$keyword*" -or "$valueData" -like "*$keyword*") {
            $regMatches.Add("  Path: $regPath")
            $regMatches.Add("    Value Name : $valueName")
            $regMatches.Add("    Value Data : $valueData")
        }
    }

    Get-ChildItem -Path $regPath -ErrorAction SilentlyContinue | ForEach-Object {
        $subKey    = $_
        $hitValues = @($subKey.GetValueNames() | Where-Object { $_ -like "*$keyword*" -or "$($subKey.GetValue($_))" -like "*$keyword*" })

        if ($subKey.PSChildName -like "*$keyword*" -or $hitValues.Count -gt 0) {
            $regMatches.Add("  Path: $($subKey.Name)")
            foreach ($v in $hitValues) {
                $regMatches.Add("    $v : $($subKey.GetValue($v))")
            }
        }
    }
}

if ($regMatches.Count -gt 0) {
    $results.Add("`n[REGISTRY PERSISTENCE MATCHES]")
    $results.AddRange($regMatches)
} else {
    $results.Add("`n[REGISTRY PERSISTENCE MATCHES]`n  No matches found.")
}

# ─────────────────────────────────────────────
# 5. BROWSER EXTENSIONS (Chrome / Edge / Brave / Firefox)
# ─────────────────────────────────────────────
Write-Output "[*] Scanning installed browser extensions..."

$extMatches = [System.Collections.Generic.List[string]]::new()

function Read-JsonFile($Path) {
    try { Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop } catch { $null }
}

function Add-ExtMatch($Browser, $Id, $Name, $Version, $Modified, [string[]]$Paths) {
    if (($Name -like "*$keyword*" -or $Id -like "*$keyword*") -and (-not $Paths[0] -or (Test-Path -LiteralPath $Paths[0]))) {
        $extMatches.Add("  Browser: $Browser")
        $extMatches.Add("    ExtensionID : $Id")
        $extMatches.Add("    Name        : $Name")
        $extMatches.Add("    Version     : $Version")
        $extMatches.Add("    Modified    : $Modified")
        foreach ($p in $Paths | Where-Object { $_ -and (Test-Path -LiteralPath $_) }) {
            $extMatches.Add("    Path        : $p")
        }
    }
}

# Chromium-based browsers
foreach ($b in 'Google\Chrome', 'Microsoft\Edge', 'BraveSoftware\Brave-Browser') {
    $browser = ($b -split '\\')[-1]
    foreach ($extDir in Get-ChildItem -Path "C:\Users\*\AppData\Local\$b\User Data\*\Extensions\*" -Directory -Force -ErrorAction SilentlyContinue | Where-Object Name -ne 'Temp') {
        $verDir = Get-ChildItem -LiteralPath $extDir.FullName -Directory -Force -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        $m = if ($verDir) { Read-JsonFile "$($verDir.FullName)\manifest.json" }
        if (-not $m) { continue }

        $name = $m.name
        # Resolve __MSG_key__ names from _locales
        if ($name -match '^__MSG_(.+)__$') {
            $msgKey  = $Matches[1]
            $loc     = "$($verDir.FullName)\_locales"
            $msgFile = @("$loc\$($m.default_locale)\messages.json", "$loc\en\messages.json") + @((Get-ChildItem -Path "$loc\*\messages.json" -File -ErrorAction SilentlyContinue).FullName) |
                Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
            $msgJson  = if ($msgFile) { Read-JsonFile $msgFile }
            $resolved = if ($msgJson) { ($msgJson.PSObject.Properties | Where-Object { $_.Name -eq $msgKey } | Select-Object -First 1).Value.message }
            if ($resolved) { $name = $resolved }
        }

        $id         = $extDir.Name
        $profileDir = $extDir.Parent.Parent.FullName
        Add-ExtMatch $browser $id $name $m.version $extDir.LastWriteTime @($extDir.FullName, "$profileDir\Local Extension Settings\$id", "$profileDir\Sync Extension Settings\$id")
    }
}

# Firefox
foreach ($ffJson in Get-ChildItem -Path 'C:\Users\*\AppData\Roaming\Mozilla\Firefox\Profiles\*\extensions.json' -File -Force -ErrorAction SilentlyContinue) {
    foreach ($a in @((Read-JsonFile $ffJson.FullName).addons | Where-Object { $_.type -eq 'extension' })) {
        $modified = if ($a.updateDate) { [DateTimeOffset]::FromUnixTimeMilliseconds([long]$a.updateDate).LocalDateTime }
        Add-ExtMatch 'Firefox' $a.id $a.defaultLocale.name $a.version $modified @($a.path, "$($ffJson.DirectoryName)\browser-extension-data\$($a.id)")
    }
}

if ($extMatches.Count -gt 0) {
    $results.Add("`n[BROWSER EXTENSION MATCHES]")
    $results.AddRange($extMatches)
} else {
    $results.Add("`n[BROWSER EXTENSION MATCHES]`n  No matches found.")
}

# ─────────────────────────────────────────────
# 6. BROWSER PREFERENCES (Extensions / Startup / Homepage)
# ─────────────────────────────────────────────
Write-Output "[*] Scanning browser Preferences for extension persistence..."

$prefMatches = [System.Collections.Generic.List[string]]::new()
$kwRegex     = [regex]::Escape($keyword)

$prefFiles = Get-ChildItem -Path @(
    foreach ($b in 'Google\Chrome', 'Microsoft\Edge', 'BraveSoftware\Brave-Browser') {
        "C:\Users\*\AppData\Local\$b\User Data\*\Preferences"
        "C:\Users\*\AppData\Local\$b\User Data\*\Secure Preferences"
    }
) -File -Force -ErrorAction SilentlyContinue

# Reads extensions.settings.<Id>.<Field> from Secure Preferences or Preferences of the same profile
function Get-PrefField($ProfileDir, $Id, $Field) {
    foreach ($Name in 'Secure Preferences', 'Preferences') {
        $P = Join-Path $ProfileDir $Name
        if (-not (Test-Path -LiteralPath $P)) { continue }
        try { $J = Get-Content -LiteralPath $P -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop } catch { continue }
        $V = $J.extensions.settings.$Id.$Field
        if ($V) { return $V }
    }
    return $null
}

# Chrome time into readable local date
function Convert-ChromeTime($Value) {
    if ("$Value" -match '^\d{11,}$') { return [DateTime]::FromFileTimeUtc([long]$Value * 10).ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss') }
    return $null
}

foreach ($file in $prefFiles) {
    $content = Get-Content -LiteralPath $file.FullName -Raw -ErrorAction SilentlyContinue
    if (-not $content -or $content -notmatch $kwRegex) { continue }

    $json = $null
    try { $json = $content | ConvertFrom-Json -ErrorAction Stop } catch { }
    if (-not $json) {
        $prefMatches.Add("  File: $($file.FullName)")
        $prefMatches.Add("    Keyword present, but JSON could not be parsed - review manually")
        continue
    }

    $hit = $false

    # Extensions
    foreach ($ext in $json.extensions.settings.PSObject.Properties) {
        $entryJson = $ext.Value | ConvertTo-Json -Depth 20 -Compress
        if ($ext.Name -notmatch $kwRegex -and $entryJson -notmatch $kwRegex) { continue }
        $hit = $true
        $id  = $ext.Name
        $e   = $ext.Value

        $uninstallUrl = if ($e.uninstall_url)       { $e.uninstall_url }       else { Get-PrefField $file.DirectoryName $id 'uninstall_url' }
        $installTime  = if ($e.first_install_time)  { $e.first_install_time }  else { Get-PrefField $file.DirectoryName $id 'first_install_time' }
        $granted      = if ($e.granted_permissions) { $e.granted_permissions } else { Get-PrefField $file.DirectoryName $id 'granted_permissions' }

        $prefMatches.Add("  File: $($file.FullName)")
        $prefMatches.Add("    ExtensionID  : $id")
        $prefMatches.Add("    Name         : $($e.manifest.name)")
        $prefMatches.Add("    Location     : $($e.location)   (1=WebStore 4=Unpacked 5=Component 10=Policy)")
        $prefMatches.Add("    Path         : $($e.path)")
        $prefMatches.Add("    State        : $(if ($e.state -eq 0 -or $e.disable_reasons) { 'Disabled' } else { 'Enabled' })")
        $prefMatches.Add("    FromWebStore : $($e.from_webstore)")
        $prefMatches.Add("    InstallTime  : $(Convert-ChromeTime $installTime)")
        $prefMatches.Add("    UninstallUrl : $uninstallUrl")
        $prefMatches.Add("    Permissions  : $(@($granted.api) -join ', ')")
        $prefMatches.Add("    Hosts        : $(@($granted.explicit_host) -join ', ')")
    }

    # Startup pages / homepage (classic browser-hijack persistence)
    foreach ($url in @($json.session.startup_urls) + @($json.homepage)) {
        if ($url -and $url -match $kwRegex) {
            $hit = $true
            $prefMatches.Add("  File: $($file.FullName)")
            $prefMatches.Add("    Startup/Homepage URL : $url")
        }
    }

    if (-not $hit) {
        $prefMatches.Add("  File: $($file.FullName)")
        $prefMatches.Add("    Keyword present outside extensions/startup settings - review manually")
    }
}

if ($prefMatches.Count -gt 0) {
    $results.Add("`n[BROWSER PREFERENCES MATCHES]")
    $results.AddRange($prefMatches)
} else {
    $results.Add("`n[BROWSER PREFERENCES MATCHES]`n  No matches found in $(@($prefFiles).Count) Preferences files.")
}

# ─────────────────────────────────────────────
# FINAL OUTPUT
# ─────────────────────────────────────────────
Write-Output ("`n" + ("=" * 60))
Write-Output "SEARCH RESULTS FOR: '$keyword'"
Write-Output ("=" * 60)

$results | ForEach-Object { Write-Output $_ }

Write-Output ("`n" + ("=" * 60))
Write-Output "Search completed at $(Get-Date)"
