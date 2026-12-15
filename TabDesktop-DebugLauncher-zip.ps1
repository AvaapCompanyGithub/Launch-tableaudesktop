[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

function Get-TableauLogPath {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Desktop', 'Prep Builder')]
        [string]$ProductType
    )

    $documentsPath = [Environment]::GetFolderPath('MyDocuments')

    switch ($ProductType) {
        'Desktop' {
            Join-Path $documentsPath 'My Tableau Repository\Logs'
        }

        'Prep Builder' {
            Join-Path $documentsPath 'My Tableau Prep Repository\Logs'
        }
    }
}

function Clear-TableauLogs {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Desktop', 'Prep Builder')]
        [string]$ProductType
    )

    $logPath = Get-TableauLogPath -ProductType $ProductType

    Write-Host ""
    Write-Host "Cleaning Tableau logs..." -ForegroundColor Cyan
    Write-Host "Log Path: $logPath" -ForegroundColor DarkGray

    if (-not (Test-Path -LiteralPath $logPath -PathType Container)) {
        Write-Warning "Log directory not found."
        return
    }

    try {
        $items = @(
            Get-ChildItem `
                -LiteralPath $logPath `
                -Force `
                -ErrorAction Stop
        )

        if ($items.Count -eq 0) {
            Write-Host "Log directory is already empty." `
                -ForegroundColor Yellow
            return
        }

        $itemCount = $items.Count

        $items |
            Remove-Item `
                -Recurse `
                -Force `
                -ErrorAction Stop

        Write-Host "Deleted $itemCount items from the log directory." `
            -ForegroundColor Green
    }
    catch {
        Write-Warning "Failed to completely clean the log directory."
        Write-Warning $_.Exception.Message

        $remainingItems = @(
            Get-ChildItem `
                -LiteralPath $logPath `
                -Force `
                -ErrorAction SilentlyContinue
        )

        if ($remainingItems.Count -gt 0) {
            Write-Host ""
            Write-Host "Remaining items:" -ForegroundColor Yellow

            $remainingItems |
                Select-Object Name, LastWriteTime |
                Format-Table -AutoSize
        }
    }
}

function Read-YesNoResponse {
    param(
        [Parameter(Mandatory)]
        [string]$Prompt
    )

    do {
        $response = Read-Host "$Prompt [Y/N]"

        switch -Regex ($response.Trim()) {
            '^(y|yes)$' {
                return $true
            }

            '^(n|no)$' {
                return $false
            }

            default {
                Write-Warning "Please enter Y or N."
            }
        }
    } while ($true)
}

function Compress-TableauLogs {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Desktop', 'Prep Builder')]
        [string]$ProductType
    )

    $logPath = Get-TableauLogPath -ProductType $ProductType

    Write-Host ""
    Write-Host "Preparing Tableau logs..." -ForegroundColor Cyan
    Write-Host "Log Path: $logPath" -ForegroundColor DarkGray

    if (-not (Test-Path -LiteralPath $logPath -PathType Container)) {
        Write-Warning "Log directory not found: $logPath"
        return $null
    }

    $logItems = @(
        Get-ChildItem `
            -LiteralPath $logPath `
            -Force `
            -ErrorAction SilentlyContinue
    )

    if ($logItems.Count -eq 0) {
        Write-Warning "No log files were found to package."
        return $null
    }

    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

    $productName = switch ($ProductType) {
        'Desktop' {
            'Tableau-Desktop'
        }

        'Prep Builder' {
            'Tableau-Prep-Builder'
        }
    }

    $archiveName = "$productName-Logs-$timestamp.zip"
    $archivePath = Join-Path $logPath $archiveName

    # Create the archive outside the Logs directory so it cannot include itself.
    $tempArchivePath = Join-Path `
        ([System.IO.Path]::GetTempPath()) `
        "$([guid]::NewGuid().ToString('N')).zip"

    try {
        Write-Host "Creating log archive..." -ForegroundColor Cyan

        Compress-Archive `
            -LiteralPath $logItems.FullName `
            -DestinationPath $tempArchivePath `
            -CompressionLevel Optimal `
            -Force `
            -ErrorAction Stop

        Move-Item `
            -LiteralPath $tempArchivePath `
            -Destination $archivePath `
            -Force `
            -ErrorAction Stop

        Write-Host ""
        Write-Host "Log archive created successfully:" `
            -ForegroundColor Green
        Write-Host "  $archivePath" `
            -ForegroundColor Green

        return $archivePath
    }
    catch {
        Write-Warning "Failed to create the log archive."
        Write-Warning $_.Exception.Message

        if (Test-Path -LiteralPath $tempArchivePath) {
            Remove-Item `
                -LiteralPath $tempArchivePath `
                -Force `
                -ErrorAction SilentlyContinue
        }

        return $null
    }
}

function Open-TableauLogDirectory {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Desktop', 'Prep Builder')]
        [string]$ProductType,

        [string]$ArchivePath
    )

    $logPath = Get-TableauLogPath -ProductType $ProductType

    if (-not (Test-Path -LiteralPath $logPath -PathType Container)) {
        Write-Warning "Cannot open log directory because it does not exist:"
        Write-Warning $logPath
        return
    }

    try {
        # If an archive was created, open Explorer with the ZIP selected.
        if (
            -not [string]::IsNullOrWhiteSpace($ArchivePath) -and
            (Test-Path -LiteralPath $ArchivePath -PathType Leaf)
        ) {
            Start-Process `
                -FilePath 'explorer.exe' `
                -ArgumentList "/select,`"$ArchivePath`"" `
                -ErrorAction Stop
        }
        else {
            Start-Process `
                -FilePath 'explorer.exe' `
                -ArgumentList "`"$logPath`"" `
                -ErrorAction Stop
        }
    }
    catch {
        Write-Warning "Unable to open the log directory in Windows Explorer."
        Write-Warning $_.Exception.Message
    }
}

$RegPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
)

Write-Host 'Searching for Tableau installations...' `
    -ForegroundColor Cyan

$installedVersions = @(
    Get-ItemProperty `
        -Path $RegPaths `
        -ErrorAction SilentlyContinue |

        Where-Object {
            $_.DisplayName -like 'Tableau *'
        } |

        Where-Object {
            $_.UninstallString -like 'msiexec.exe*'
        } |

        # Prevent Join-Path from receiving a null InstallLocation.
        Where-Object {
            -not [string]::IsNullOrWhiteSpace($_.InstallLocation)
        } |

        ForEach-Object {
            $productType = if (
                $_.DisplayName -like 'Tableau Prep Builder*'
            ) {
                'Prep Builder'
            }
            else {
                'Desktop'
            }

            $executable = if ($productType -eq 'Prep Builder') {
                Join-Path `
                    $_.InstallLocation `
                    'Tableau Prep Builder.exe'
            }
            else {
                Join-Path `
                    $_.InstallLocation `
                    'bin\tableau.exe'
            }

            [PSCustomObject]@{
                DisplayName     = $_.DisplayName
                DisplayVersion  = $_.DisplayVersion
                ProductType     = $productType
                InstallLocation = $_.InstallLocation
                Executable      = $executable
            }
        } |

        Where-Object {
            Test-Path `
                -LiteralPath $_.Executable `
                -PathType Leaf
        } |

        Sort-Object Executable -Unique
)

if ($installedVersions.Count -eq 0) {
    Write-Error 'No Tableau Desktop or Prep Builder installations found.'
    exit 1
}

for ($i = 0; $i -lt $installedVersions.Count; $i++) {
    $installedVersions[$i] |
        Add-Member `
            -MemberType NoteProperty `
            -Name Selection `
            -Value ($i + 1) `
            -Force
}

Write-Host ""
Write-Host "Discovered Tableau installations:" `
    -ForegroundColor Green

$installedVersions |
    Select-Object `
        Selection,
        ProductType,
        DisplayName,
        DisplayVersion |
    Format-Table -AutoSize

do {
    Write-Host ""

    $selection = Read-Host `
        "Select a version to launch [1-$($installedVersions.Count)]"

    $selectionNumber = 0

    $validSelection =
        [int]::TryParse($selection, [ref]$selectionNumber) -and
        $selectionNumber -ge 1 -and
        $selectionNumber -le $installedVersions.Count

    if (-not $validSelection) {
        Write-Warning "Please enter a valid selection."
    }
} until ($validSelection)

$selectedVersion = $installedVersions[$selectionNumber - 1]

Write-Host ""
Write-Host "Selected:" -ForegroundColor Cyan
Write-Host "  $($selectedVersion.DisplayName)"

Clear-TableauLogs `
    -ProductType $selectedVersion.ProductType

Write-Host ""
Write-Host "Launching in debug mode..." `
    -ForegroundColor Cyan

Write-Host "Executable: $($selectedVersion.Executable)" `
    -ForegroundColor DarkGray

Write-Host `
    "Arguments: -DLogLevel=debug -DOverride=ExternalBrowserOAuth:off" `
    -ForegroundColor DarkGray

try {
    $tableauProcess = Start-Process `
        -FilePath $selectedVersion.Executable `
        -ArgumentList @(
            '-DLogLevel=debug'
            '-DOverride=ExternalBrowserOAuth:off'
        ) `
        -WorkingDirectory (Split-Path -Path $selectedVersion.Executable -Parent) `
        -PassThru `
        -ErrorAction Stop

    Write-Host ""
    Write-Host "Tableau launched successfully." `
        -ForegroundColor Green

    Write-Host "Waiting for $($selectedVersion.DisplayName) to close..." `
        -ForegroundColor Cyan

    $tableauProcess.WaitForExit()

    Write-Host ""
    Write-Host "$($selectedVersion.DisplayName) has closed." `
        -ForegroundColor Green
}
catch {
    Write-Error "Unable to launch or monitor Tableau: $($_.Exception.Message)"
    exit 1
}

#
# Ask whether the logs will be sent to someone
#
$sendLogs = Read-YesNoResponse `
    -Prompt 'Are you sending these logs to someone else?'

$archivePath = $null

if ($sendLogs) {
    $archivePath = Compress-TableauLogs `
        -ProductType $selectedVersion.ProductType
}
else {
    Write-Host ""
    Write-Host "The logs will not be compressed." `
        -ForegroundColor Yellow
}

#
# Open the log directory after we're finished
#
Open-TableauLogDirectory `
    -ProductType $selectedVersion.ProductType `
    -ArchivePath $archivePath

Write-Host ""
Write-Host "Log collection workflow completed." `
    -ForegroundColor Green