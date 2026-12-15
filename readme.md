Tableau Desktop / Prep Debug Launcher
Overview
The Tableau Desktop / Prep Debug Launcher is a PowerShell utility that discovers all locally installed versions of Tableau Desktop and Tableau Prep Builder, allows the user to select a version, clears the application's existing log files, and launches the selected version with debug logging enabled.

This utility is intended for Tableau administrators, support engineers, and developers who need to reproduce issues while collecting a clean set of debug logs.

Features
Automatically discovers installed Tableau Desktop and Tableau Prep Builder versions from the Windows registry.
Supports side-by-side Tableau installations.
Displays all discovered versions in a numbered selection menu.
Validates executable locations before presenting them as launch options.
Removes existing Tableau log files before launch.
Launches the selected version with:
-DLogLevel=debug
Eliminates the need to manually locate executables and clear logs before troubleshooting.
Requirements
Operating System
Windows 10
Windows 11
Windows Server (where Desktop or Prep Builder is installed)
PowerShell
Windows PowerShell 5.1 or later
Tableau Products
One or more of:

Tableau Desktop
Tableau Prep Builder
How It Works
1. Discover Installed Versions
The script searches the following registry locations:

HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall
HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall
HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall
Only Tableau installations that:

Have a valid InstallLocation
Have an MSI-based uninstall entry
Contain a valid executable
are presented to the user.

2. Select a Version
The script displays all discovered installations:

Selection ProductType   DisplayName
--------- -----------   ----------------------------------------
1         Desktop       Tableau 2025.3
2         Desktop       Tableau 2026.2
3         Prep Builder  Tableau Prep Builder 2025.1
The user selects the desired version by entering the corresponding number.

3. Clean Existing Logs
Prior to launch, the script removes all contents of the appropriate log directory.

Tableau Desktop
%USERPROFILE%\Documents\My Tableau Repository\Logs
Tableau Prep Builder
%USERPROFILE%\Documents\My Tableau Prep Repository\Logs
This ensures that any logs generated after launch belong only to the current reproduction attempt.

Warning

Existing log files are permanently deleted.

This script is intended for troubleshooting scenarios where a clean log set is required.

4. Launch in Debug Mode
The selected application is launched using:

-DLogLevel=debug
Example:

"C:\Program Files\Tableau\Tableau 2026.2\bin\tableau.exe" -DLogLevel=debug
or

"C:\Program Files\Tableau\Tableau Prep Builder 2025.1\Tableau Prep Builder.exe" -DLogLevel=debug
Running the Script
Open PowerShell and execute:

.\TabDesktop-DebugLauncher.ps1
The script will:

Discover installed Tableau products.
Display available versions.
Prompt for a selection.
Remove existing logs.
Launch the selected application in debug mode.
Example Session
Searching for Tableau installations...

Discovered Tableau installations:

Selection ProductType  DisplayName
--------- -----------  --------------------------
1         Desktop      Tableau 2025.3
2         Desktop      Tableau 2026.2
3         Prep Builder Tableau Prep Builder 2025.1

Select a version to launch [1-3]: 2

Selected:
  Tableau 2026.2

Cleaning Tableau logs...
Log Path:
C:\Users\username\Documents\My Tableau Repository\Logs

Deleted 47 items from log directory.

Launching in debug mode...
Executable:
C:\Program Files\Tableau\Tableau 2026.2\bin\tableau.exe

Launch command submitted successfully.
Troubleshooting
No Tableau Installations Found
Verify that:

Tableau Desktop or Prep Builder is installed.
The installation was performed for the current user or local machine.
The installation contains valid registry entries.
The executable still exists in the installation directory.
Log Directory Not Found
The script expects the standard Tableau repository locations:

Desktop:

Documents\My Tableau Repository\Logs
Prep Builder:

Documents\My Tableau Prep Repository\Logs
If these directories do not exist, launch the application once normally to initialize the repository.

Access Denied During Log Cleanup
Ensure:

Tableau Desktop is not currently running.
Tableau Prep Builder is not currently running.
No log files are open in another application.
Intended Use
This utility is designed for:

Tableau administrators
Tableau Server administrators supporting Desktop users
Tableau Support Engineers
Internal troubleshooting and reproduction scenarios
It is not intended as an end-user productivity tool.

Version History
1.0
Initial release.

Features:

Multi-version Tableau discovery
Tableau Desktop support
Tableau Prep Builder support
Automatic log cleanup
Debug-mode launch support