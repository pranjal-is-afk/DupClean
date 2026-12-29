#Requires -Version 5.1
<#
.SYNOPSIS
    Scans a directory or drive (read-only) for byte-identical duplicate files.

.DESCRIPTION
    Groups non-empty files by exact byte size, computes SHA-256 hashes only for
    size-matching candidates, and exports a CSV report listing a suggested Keep
    copy (shortest path) alongside each duplicate. Does not modify or delete files.

.PARAMETER Root
    The folder or drive path to scan recursively.

.PARAMETER ReportPath
    Optional output path for the CSV report. Defaults to Exact-Duplicates-Report.csv
    inside the scanned Root directory.

.EXAMPLE
    .\Find-ExactDuplicates.ps1 -Root "E:\"

.EXAMPLE
    .\Find-ExactDuplicates.ps1 -Root "D:\Media" -ReportPath "C:\Temp\media-dupes.csv"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Root,

    [Parameter(Mandatory = $false)]
    [string]$ReportPath
)

$ErrorActionPreference = "Continue"

if (-not (Test-Path -LiteralPath $Root -PathType Container)) {
    Write-Host "Folder not found: $Root" -ForegroundColor Red
    exit 1
}

$Root = (Resolve-Path -LiteralPath $Root).Path

if ([string]::IsNullOrWhiteSpace($ReportPath)) {
    $ReportPath = Join-Path $Root "Exact-Duplicates-Report.csv"
}
else {
    $ReportParent = Split-Path -Path $ReportPath -Parent
    if (-not [string]::IsNullOrWhiteSpace($ReportParent) -and -not (Test-Path -LiteralPath $ReportParent -PathType Container)) {
        Write-Host "Report output folder not found: $ReportParent" -ForegroundColor Red
        exit 1
    }
    $ReportPath = [System.IO.Path]::GetFullPath($ReportPath)
}

Write-Host "`nScanning $Root (read-only)..." -ForegroundColor Cyan

$Files = Get-ChildItem -LiteralPath $Root -File -Recurse -ErrorAction SilentlyContinue |
    Where-Object {
        $_.FullName -ne $ReportPath -and
        $_.Length -gt 0 -and
        ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0 -and
        ($_.Attributes -band [IO.FileAttributes]::System) -eq 0 -and
        $_.FullName -notmatch '(?i)\\(\$RECYCLE\.BIN|System Volume Information)(\\|$)'
    }

$FileCount = @($Files).Count
Write-Host "Found $FileCount non-empty files." -ForegroundColor Green

if ($FileCount -lt 2) {
    Write-Host "Not enough files to compare." -ForegroundColor Yellow
    exit 0
}

Write-Host "Grouping files by size..."

$SizeGroups = @($Files |
    Group-Object Length |
    Where-Object { $_.Count -gt 1 })

$DuplicateGroups = [System.Collections.Generic.List[object]]::new()
$GroupNumber = 0
$TotalGroups = $SizeGroups.Count

foreach ($SizeGroup in $SizeGroups) {
    $GroupNumber++

    Write-Progress `
        -Activity "Checking duplicate files" `
        -Status "Group $GroupNumber of $TotalGroups" `
        -PercentComplete (($GroupNumber / [Math]::Max(1, $TotalGroups)) * 100)

    $HashGroups = @{}

    foreach ($File in $SizeGroup.Group) {
        try {
            $Hash = (Get-FileHash -LiteralPath $File.FullName -Algorithm SHA256 -ErrorAction Stop).Hash

            if (-not $HashGroups.ContainsKey($Hash)) {
                $HashGroups[$Hash] = [System.Collections.Generic.List[object]]::new()
            }

            $HashGroups[$Hash].Add($File)
        }
        catch {
            Write-Warning "Could not read: $($File.FullName)"
        }
    }

    foreach ($Hash in $HashGroups.Keys) {
        $MatchedFiles = $HashGroups[$Hash]

        if ($MatchedFiles.Count -gt 1) {
            # Suggest keeping the copy with the shortest path.
            $Sorted = @($MatchedFiles | Sort-Object { $_.FullName.Length }, FullName)
            $Keep = $Sorted[0]
            $Duplicates = @($Sorted | Select-Object -Skip 1)

            $DuplicateGroups.Add([PSCustomObject]@{
                Hash       = $Hash
                SizeBytes  = $Keep.Length
                Keep       = $Keep.FullName
                Duplicates = $Duplicates
            })
        }
    }
}

Write-Progress -Activity "Checking duplicate files" -Completed

$Rows = [System.Collections.Generic.List[object]]::new()
$GroupNumber = 0
$RecoverableBytes = [long]0
$DuplicateCount = 0

foreach ($Group in $DuplicateGroups) {
    $GroupNumber++

    foreach ($Duplicate in $Group.Duplicates) {
        $DuplicateCount++
        $RecoverableBytes += $Duplicate.Length

        $Rows.Add([PSCustomObject]@{
            Group      = $GroupNumber
            Hash       = $Group.Hash
            SizeBytes  = $Group.SizeBytes
            Keep       = $Group.Keep
            Duplicate  = $Duplicate.FullName
        })
    }
}

Write-Host "`n========== RESULTS ==========" -ForegroundColor Cyan
Write-Host "Duplicate groups: $($DuplicateGroups.Count)"
Write-Host "Duplicate files:  $DuplicateCount"
Write-Host ("Recoverable space: {0:N2} GB" -f ($RecoverableBytes / 1GB))

if ($DuplicateCount -eq 0) {
    Write-Host "`nNo byte-identical duplicates found." -ForegroundColor Green
    exit 0
}

$Rows | Export-Csv -LiteralPath $ReportPath -NoTypeInformation -Encoding UTF8
Write-Host "Report saved to: $ReportPath" -ForegroundColor Green
Write-Host "`nSCAN ONLY: No files were modified or deleted." -ForegroundColor Yellow
