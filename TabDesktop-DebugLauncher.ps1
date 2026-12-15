[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

function Test-TableauRunning {

    $tableauProcesses = @(
        Get-Process -ErrorAction SilentlyContinue |
            Where-Object {
                $_.ProcessName -eq 'tableau' -or
                $_.ProcessName -eq 'Tableau Prep Builder'
            }
    )

    if ($tableauProcesses.Count -gt 0) {

        Write-Host ""
        Write-Host "WARNING: Tableau is currently running." `
            -ForegroundColor Yellow

        Write-Host ""
        Write-Host "The following Tableau applications were detected:" `
            -ForegroundColor Yellow

        $tableauProcesses |
            Select-Object `
                @{Name='Application'; Expression={$_.ProcessName}},
                Id |
            Format-Table -AutoSize

        Write-Host "Please safely exit all running instances of" `
            -ForegroundColor Yellow
        Write-Host "Tableau Desktop and Tableau Prep Builder before" `
            -ForegroundColor Yellow
        Write-Host "running this script again." `
            -ForegroundColor Yellow

        Write-Host ""
        Write-Host "No logs were deleted." `
            -ForegroundColor Green

        Write-Host "Exiting." -ForegroundColor Cyan

        exit 1
    }

    Write-Host ""
    Write-Host "No running instances of Tableau Desktop or Prep Builder were found." `
        -ForegroundColor Green

    Write-Host "Continuing..." -ForegroundColor Cyan
    Write-Host ""
}

function Clear-TableauLogs {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Desktop','Prep Builder')]
        [string]$ProductType
    )

    $documentsPath = [Environment]::GetFolderPath('MyDocuments')

    $logPath = switch ($ProductType) {
        'Desktop' {
            Join-Path $documentsPath 'My Tableau Repository\Logs'
        }
        'Prep Builder' {
            Join-Path $documentsPath 'My Tableau Prep Repository\Logs'
        }
    }

    Write-Host ""
    Write-Host "Cleaning Tableau logs..." -ForegroundColor Cyan
    Write-Host "Log Path: $logPath" -ForegroundColor DarkGray

    if (-not (Test-Path $logPath)) {
        Write-Warning "Log directory not found."
        return
    }

    try {
        $items = Get-ChildItem -Path $logPath -Force

        if (-not $items) {
            Write-Host "Log directory is already empty." `
                -ForegroundColor Yellow
            return
        }

        $itemCount = $items.Count

        Get-ChildItem -Path $logPath -Force |
            Remove-Item -Recurse -Force -ErrorAction Stop

        Write-Host "Deleted $itemCount items from log directory." `
            -ForegroundColor Green
    }
    catch {
        Write-Warning "Failed to completely clean log directory."
        Write-Warning $_.Exception.Message

        $remainingItems = Get-ChildItem -Path $logPath -Force -ErrorAction SilentlyContinue

        if ($remainingItems) {
            Write-Host ""
            Write-Host "Remaining items:" -ForegroundColor Yellow

            $remainingItems |
                Select-Object Name, LastWriteTime |
                Format-Table -AutoSize
        }
    }
}

Test-TableauRunning

$RegPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
)

Write-Host 'Searching for Tableau installations...' `
    -ForegroundColor Cyan

$installedVersions = @(
    Get-ItemProperty -Path $RegPaths -ErrorAction SilentlyContinue |

    Where-Object {
        $_.DisplayName -like 'Tableau *'
    } |

    Where-Object {
        $_.UninstallString -like 'msiexec.exe*'
    } |

    ForEach-Object {

        $productType = if ($_.DisplayName -like 'Tableau Prep Builder*') {
            'Prep Builder'
        }
        else {
            'Desktop'
        }

        $executable = if ($productType -eq 'Prep Builder') {
            Join-Path $_.InstallLocation 'Tableau Prep Builder.exe'
        }
        else {
            Join-Path $_.InstallLocation 'bin\tableau.exe'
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
        -not [string]::IsNullOrWhiteSpace($_.InstallLocation) -and
        (Test-Path $_.Executable)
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

Clear-TableauLogs -ProductType $selectedVersion.ProductType

Write-Host ""
Write-Host "Launching in debug mode..." `
    -ForegroundColor Cyan
Write-Host "Executable: $($selectedVersion.Executable)" `
    -ForegroundColor DarkGray

Start-Process `
    -FilePath $selectedVersion.Executable `
    -ArgumentList '-DLogLevel=debug', '-DLogDetail=HTTPRequestor','-DOverride=ExternalBrowserOAuth:off'`
    -WorkingDirectory (Split-Path $selectedVersion.Executable -Parent)

Write-Host ""
Write-Host "Launch command submitted successfully." `
    -ForegroundColor Green