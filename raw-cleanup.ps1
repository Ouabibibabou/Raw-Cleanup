<#
Preview unmatched RAW files, then move them to a reversible quarantine.
Windows PowerShell 5.1 and PowerShell 7 compatible. Only immediate files are scanned.
#>
param(
    [string] $JpegFolder,
    [string] $RawFolder,
    [switch] $PreviewOnly,
    [switch] $Apply,
    [string] $RestoreFrom
)

$ErrorActionPreference = 'Stop'

function Resolve-Folder([string] $InputPath, [string] $Label) {
    if ([string]::IsNullOrWhiteSpace($InputPath)) {
        throw "$Label path is empty."
    }
    $clean = $InputPath.Trim().Trim('"')
    $item = Get-Item -LiteralPath $clean -ErrorAction Stop
    if (-not $item.PSIsContainer) {
        throw "$Label is not a folder: $clean"
    }
    return $item.FullName
}

function Restore-Files([string] $ManifestPath) {
    $manifestFile = Get-Item -LiteralPath $ManifestPath -ErrorAction Stop
    $entries = @(Import-Csv -LiteralPath $manifestFile.FullName -Encoding UTF8)
    if ($entries.Count -eq 0 -or
        @($entries | Where-Object { -not $_.OriginalPath -or -not $_.QuarantinePath }).Count -gt 0) {
        throw 'The manifest is empty or invalid.'
    }

    $restored = 0
    $skipped = 0
    foreach ($entry in $entries) {
        if (-not (Test-Path -LiteralPath $entry.QuarantinePath -PathType Leaf)) {
            $skipped++
            Write-Host "[SKIP] Not in quarantine: $($entry.QuarantinePath)"
            continue
        }
        if (Test-Path -LiteralPath $entry.OriginalPath) {
            $skipped++
            Write-Warning "Original path already exists; not overwriting: $($entry.OriginalPath)"
            continue
        }
        Move-Item -LiteralPath $entry.QuarantinePath -Destination $entry.OriginalPath -ErrorAction Stop
        $restored++
        Write-Host "[RESTORED] $($entry.OriginalPath)"
    }
    Write-Host "Restored: $restored; skipped: $skipped"
}

try {
    if ($RestoreFrom) {
        if ($JpegFolder -or $RawFolder -or $PreviewOnly -or $Apply) {
            throw '-RestoreFrom cannot be combined with cleanup options.'
        }
        Restore-Files $RestoreFrom
        exit 0
    }
    if ($PreviewOnly -and $Apply) {
        throw 'Choose either -PreviewOnly or -Apply.'
    }
    if (-not $JpegFolder) { $JpegFolder = Read-Host 'Final JPEG folder (drag a folder here)' }
    if (-not $RawFolder) { $RawFolder = Read-Host 'Original RAW folder (drag a folder here)' }
    $jpegRoot = Resolve-Folder $JpegFolder 'JPEG'
    $rawRoot = Resolve-Folder $RawFolder 'RAW'
    if ([string]::Equals($rawRoot, [IO.Path]::GetPathRoot($rawRoot), [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Select a RAW job folder, not the root of a drive.'
    }
    if ([string]::Equals($jpegRoot, $rawRoot, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'The JPEG and RAW folders must be different.'
    }

    $jpegExts = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    [void] $jpegExts.Add('.jpg')
    [void] $jpegExts.Add('.jpeg')
    $rawExts = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($ext in @('.arw','.cr2','.cr3','.dng','.nef','.nrw','.orf','.raf','.rw2','.pef','.srw','.xmp')) {
        [void] $rawExts.Add($ext)
    }
    $jpegNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $jpegs = @(Get-ChildItem -LiteralPath $jpegRoot -File -Force |
        Where-Object { $jpegExts.Contains($_.Extension) })
    foreach ($file in $jpegs) { [void] $jpegNames.Add($file.BaseName) }
    if ($jpegs.Count -eq 0) { throw 'No JPG/JPEG files found. Nothing was moved.' }

    $raws = @(Get-ChildItem -LiteralPath $rawRoot -File -Force |
        Where-Object { $rawExts.Contains($_.Extension) })
    $candidates = @($raws | Where-Object { -not $jpegNames.Contains($_.BaseName) } |
        Sort-Object -Property Name)
    $kept = $raws.Count - $candidates.Count

    Write-Host "JPEG files: $($jpegs.Count); RAW/XMP files: $($raws.Count); kept: $kept; candidates: $($candidates.Count)"
    Write-Host "JPEG folder: $jpegRoot"
    Write-Host "RAW folder:  $rawRoot"
    foreach ($file in $candidates) { Write-Host "[CANDIDATE] $($file.FullName)" }
    if ($candidates.Count -eq 0) {
        Write-Host 'Nothing to move.'
        exit 0
    }
    if ($kept -eq 0) {
        throw 'No RAW/XMP base name matches a JPEG. Check the folders and naming; nothing was moved.'
    }
    if ($PreviewOnly) {
        Write-Host 'Preview only. Nothing was moved.'
        exit 0
    }

    if (-not $Apply) {
        $answer = Read-Host 'Type MOVE to move the candidates into quarantine, or press Enter to cancel'
        if ($answer -cne 'MOVE') {
            Write-Host 'Cancelled. Nothing was moved.'
            exit 0
        }
    }

    $parent = Split-Path -Path $rawRoot -Parent
    $quarantineBase = Join-Path $parent '.raw-cleanup-quarantine'
    $runName = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
    $quarantine = Join-Path $quarantineBase $runName
    [void] (New-Item -ItemType Directory -Path $quarantine -Force)

    $manifest = Join-Path $quarantine 'manifest.csv'
    $plan = @($candidates | ForEach-Object {
        [pscustomobject]@{
            OriginalPath   = $_.FullName
            QuarantinePath = Join-Path $quarantine $_.Name
        }
    })
    $plan | Export-Csv -LiteralPath $manifest -NoTypeInformation -Encoding UTF8

    $moved = 0
    $failed = 0
    foreach ($entry in $plan) {
        try {
            if (Test-Path -LiteralPath $entry.QuarantinePath) {
                throw 'Destination already exists.'
            }
            Move-Item -LiteralPath $entry.OriginalPath -Destination $entry.QuarantinePath -ErrorAction Stop
            $moved++
            Write-Host "[MOVED] $($entry.OriginalPath)"
        }
        catch {
            $failed++
            Write-Warning "Failed to move $($entry.OriginalPath): $_"
        }
    }
    Write-Host "Moved: $moved; failed: $failed; manifest: $manifest"
    if ($failed -gt 0) { exit 2 }
    exit 0
}
catch {
    [Console]::Error.WriteLine("[ERROR] $($_.Exception.Message)")
    exit 1
}
