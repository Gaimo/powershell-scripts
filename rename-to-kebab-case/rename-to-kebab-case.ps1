<#
.SYNOPSIS
    Recursively renames files in a directory to a kebab-case, lowercase format.

.DESCRIPTION
    Converts spaces and underscores to hyphens, removes special characters, and makes
    filenames lowercase. Tracks processed files in a cache to optimize performance
    and avoid redundant work in future runs. It includes a collision handler to
    prevent overwriting existing files, and supports a Simulation Mode (-WhatIf).

.PARAMETER TargetDirectory
    The path to the directory containing the files to rename. Defaults to the current directory.

.PARAMETER WhatIf
    Activates Simulation Mode. Shows what files would be renamed without modifying the disk.

.PARAMETER RunInScriptFolder
    Forces the script to run in the exact folder where the script file is located, ignoring TargetDirectory.
#>

param (
    [Parameter(Mandatory=$false, Position=0)]
    [string]$TargetDirectory = ".\",

    [switch]$WhatIf,

    [switch]$RunInScriptFolder
)

$ErrorActionPreference = "Stop"

if ($RunInScriptFolder) {
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $TargetDirectory = $PSScriptRoot
    } else {
        Write-Warning "-RunInScriptFolder was passed, but script is not running from a saved file. Falling back to current directory."
        $TargetDirectory = ".\"
    }
}

# Resolve the absolute path of the target directory
if (-not (Test-Path -LiteralPath $TargetDirectory -PathType Container)) {
    Write-Error "The directory '$TargetDirectory' does not exist."
    return
}

$TargetDirectory = (Resolve-Path -LiteralPath $TargetDirectory).ProviderPath
$CacheFile = Join-Path -Path $TargetDirectory -ChildPath ".rename_cache"
$Cache = @{}

# Load existing cache (List of processed file paths)
if (Test-Path -LiteralPath $CacheFile) {
    try {
        $CacheContent = Get-Content -LiteralPath $CacheFile -ErrorAction Stop | ConvertFrom-Json
        if ($null -ne $CacheContent) {
            foreach ($path in $CacheContent) {
                # Store lowercase path in cache to handle Windows' case-insensitivity
                $Cache[$path.ToLowerInvariant()] = $true
            }
        }
    }
    catch {
        Write-Warning "Failed to read cache file. Starting with an empty cache."
    }
}

Write-Host "Scanning '$TargetDirectory' for files..." -ForegroundColor Cyan

# Gather files (excluding the cache file and the script itself)
$ScriptPath = if ($PSCommandPath) { $PSCommandPath } else { "" }
$Files = Get-ChildItem -LiteralPath $TargetDirectory -File -Recurse | Where-Object { $_.FullName -ne $CacheFile -and $_.FullName -ne $ScriptPath }

$ProcessedCount = 0
$SkippedCount = 0
$NewProcessedPaths = @()

foreach ($File in $Files) {
    $OriginalPath = $File.FullName
    $OriginalName = $File.BaseName
    $OriginalExt = $File.Extension

    # 1. Check cache to avoid redundant work
    if ($Cache.ContainsKey($OriginalPath.ToLowerInvariant())) {
        $SkippedCount++
        continue
    }

    # 2. Transformation Logic
    $NewName = $OriginalName.ToLowerInvariant()
    $NewExt = $OriginalExt.ToLowerInvariant()

    # Convert spaces and underscores to hyphens
    $NewName = $NewName -replace '[\s_]+', '-'
    
    # Remove all characters except lowercase letters, numbers, and hyphens
    $NewName = $NewName -replace '[^a-z0-9\-]', ''
    
    # Collapse consecutive hyphens and trim from edges
    $NewName = $NewName -replace '-+', '-'
    $NewName = $NewName.Trim('-')

    # Fallback if filename becomes completely empty (e.g., if it was only special characters "%#@!.txt")
    if ([string]::IsNullOrWhiteSpace($NewName)) {
        $NewName = "file"
    }

    $NewFileName = "$NewName$NewExt"
    $NewPath = Join-Path -Path $File.DirectoryName -ChildPath $NewFileName

    # If the exact filename matches (case-sensitive check), it's already perfectly conformant
    if ("$OriginalName$OriginalExt" -ceq $NewFileName) {
        $NewProcessedPaths += $OriginalPath
        $SkippedCount++
        continue
    }

    # 3. Collision Handling
    $Counter = 1
    $FinalNewPath = $NewPath
    $FinalNewFileName = $NewFileName

    # Check for collision 
    # (Notice: We must confirm it's not simply the *same file* just undergoing a case-change rename)
    while ((Test-Path -LiteralPath $FinalNewPath) -and ($FinalNewPath.ToLowerInvariant() -ne $OriginalPath.ToLowerInvariant())) {
        $FinalNewFileName = "$NewName-$Counter$NewExt"
        $FinalNewPath = Join-Path -Path $File.DirectoryName -ChildPath $FinalNewFileName
        $Counter++
    }

    # 4. Safe Execution Engine
    if ($WhatIf) {
        Write-Host "[WhatIf] Rename: '$($File.Name)' -> '$FinalNewFileName'" -ForegroundColor Yellow
    }
    else {
        try {
            # Windows case-only rename workaround: Rename to a temporary name first
            if ($FinalNewPath.ToLowerInvariant() -eq $OriginalPath.ToLowerInvariant()) {
                $TempPath = "$OriginalPath.tmp_rename"
                Rename-Item -LiteralPath $OriginalPath -NewName (Split-Path $TempPath -Leaf) -ErrorAction Stop
                Rename-Item -LiteralPath $TempPath -NewName $FinalNewFileName -ErrorAction Stop
            }
            else {
                Rename-Item -LiteralPath $OriginalPath -NewName $FinalNewFileName -ErrorAction Stop
            }

            Write-Host "Renamed: '$($File.Name)' -> '$FinalNewFileName'" -ForegroundColor Green
            $NewProcessedPaths += $FinalNewPath
            $ProcessedCount++
        }
        catch {
            Write-Error "Error renaming '$OriginalPath': $_"
        }
    }
}

# 5. Idempotency Cache Updates
if (-not $WhatIf -and $NewProcessedPaths.Count -gt 0) {
    try {
        # Combine old cache keys with new processed paths, ensuring uniqueness
        $AllPaths = @($Cache.Keys) + @($NewProcessedPaths | ForEach-Object { $_.ToLowerInvariant() }) | Select-Object -Unique
        
        # Save as a JSON string array
        $AllPaths | ConvertTo-Json -Compress | Set-Content -LiteralPath $CacheFile -ErrorAction Stop
        Write-Host "`nCache updated at '$CacheFile'" -ForegroundColor DarkGray
    }
    catch {
        Write-Warning "Could not save the cache file: $_"
    }
}

Write-Host "`nSummary:" -ForegroundColor Cyan
Write-Host "Renamed : $ProcessedCount files"
Write-Host "Skipped : $SkippedCount files"
