; Optional Inno Setup 6 installer. Compile after Windows export succeeds.
[Setup]
AppId=GlobalDominion.Native
AppName=Global Dominion
AppVersion=0.15.2
DefaultDirName={localappdata}\Programs\Global Dominion
DefaultGroupName=Global Dominion
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=dist
OutputBaseFilename=GlobalDominion-Setup
Compression=lzma2
SolidCompression=yes
CloseApplications=yes
[Files]
Source: "dist\GlobalDominion.exe"; DestDir: "{app}"; Flags: ignoreversion
[Icons]
Name: "{group}\Global Dominion"; Filename: "{app}\GlobalDominion.exe"
Name: "{autodesktop}\Global Dominion"; Filename: "{app}\GlobalDominion.exe"; Tasks: desktopicon
[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"
[Run]
Filename: "{app}\GlobalDominion.exe"; Description: "Launch Global Dominion"; Flags: nowait postinstall skipifsilent
