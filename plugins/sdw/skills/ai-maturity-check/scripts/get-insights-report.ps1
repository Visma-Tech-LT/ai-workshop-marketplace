param([string]$UserReport = '')

$ErrorActionPreference = 'Stop'

$maxAgeDays = 30
$configDir = $env:CLAUDE_CONFIG_DIR
if ([string]::IsNullOrEmpty($configDir)) { $configDir = Join-Path $HOME '.claude' }
$usageDir = Join-Path $configDir 'usage-data'

# claude prints UTF-8; Windows PowerShell 5.1 would decode it with the OEM code page.
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }

function Write-Err([string]$text) {
    [Console]::Error.WriteLine($text)
}

function Get-FirstLines([string]$text, [int]$count) {
    $lines = @($text -split "`r?`n")
    return ($lines | Select-Object -First $count) -join "`n"
}

if (-not [string]::IsNullOrEmpty($UserReport) -and (Test-Path -LiteralPath $UserReport -PathType Leaf)) {
    $full = (Resolve-Path -LiteralPath $UserReport).ProviderPath
    Write-Output "REPORT=$full"
    Write-Output 'SOURCE=user'
    Write-Output ("USAGE_DIR=" + (Split-Path -Parent $full))
    exit 0
}

$err = ''
$report = ''
$cmd = Get-Command claude -ErrorAction SilentlyContinue
if ($null -ne $cmd) {
    $out = ''
    $code = 1
    try {
        $ErrorActionPreference = 'Continue'
        $raw = '' | & $cmd.Source -p '/insights' 2>&1
        $code = $LASTEXITCODE
        $out = (@($raw | ForEach-Object { "$_" }) -join "`n")
    } catch {
        $out = $_.Exception.Message
        $code = 1
    }
    $ErrorActionPreference = 'Stop'
    if ($code -eq 0) {
        $url = ''
        foreach ($l in ($out -split "`r?`n")) {
            if ($l -match '^\s*(file://.*\.html)\s*$') { $url = $Matches[1] }
        }
        $path = ''
        if ($url -ne '') {
            try { $path = ([Uri]$url).LocalPath } catch { $path = '' }
        }
        if ($path -ne '' -and (Test-Path -LiteralPath $path -PathType Leaf)) {
            $report = $path
        } else {
            $err = "claude -p `"/insights`" printed no existing report path. Output:`n" + (Get-FirstLines $out 5)
        }
    } else {
        $err = "claude -p `"/insights`" failed. Output:`n" + (Get-FirstLines $out 5)
    }
} else {
    $err = "claude command not found: claude"
}

if ($report -ne '') {
    Write-Output "REPORT=$report"
    Write-Output 'SOURCE=fresh'
    Write-Output ("USAGE_DIR=" + (Split-Path -Parent $report))
    exit 0
}

$newest = $null
$newestDate = ''
if (Test-Path -LiteralPath $usageDir -PathType Container) {
    $candidates = @(Get-ChildItem -LiteralPath $usageDir -Filter 'report-*.html' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^report-\d{4}-\d{2}-\d{2}-\d{6}\.html$' } |
        Sort-Object -Property Name -Descending)
    if ($candidates.Count -gt 0) {
        $newest = $candidates[0]
        $newestDate = $newest.Name.Substring(7, 10)
    } else {
        $plain = Join-Path $usageDir 'report.html'
        if (Test-Path -LiteralPath $plain -PathType Leaf) {
            $newest = Get-Item -LiteralPath $plain
            $newestDate = $newest.LastWriteTime.ToString('yyyy-MM-dd')
        }
    }
}

if ($null -ne $newest) {
    $cutoff = (Get-Date).AddDays(-$maxAgeDays).ToString('yyyy-MM-dd')
    if ([string]::CompareOrdinal($newestDate, $cutoff) -ge 0) {
        Write-Output ("REPORT=" + $newest.FullName)
        Write-Output 'SOURCE=fallback'
        Write-Output "REPORT_DATE=$newestDate"
        Write-Output ("USAGE_DIR=" + $newest.DirectoryName)
        Write-Err $err
        exit 0
    }
    $err = "$err`nNewest report " + $newest.FullName + " is dated $newestDate, older than $maxAgeDays days."
}

Write-Err $err
exit 1
