#define PreviewVersion "0.1.0"
[Setup]
AppId=GlobalDominion.UnityPreview
AppName=Global Dominion Unity Preview
AppVersion={#PreviewVersion}
DefaultDirName={localappdata}\Programs\Global Dominion Unity Preview
DefaultGroupName=Global Dominion Unity Preview
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\..\dist\UnityInstaller
OutputBaseFilename=GlobalDominion-Unity-Preview-Setup
Compression=lzma2
SolidCompression=yes
CloseApplications=yes
[Files]
Source: "..\..\build\StandaloneWindows64\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{group}\Global Dominion Unity Preview"; Filename: "{app}\GlobalDominion.exe"
[Run]
Filename: "{app}\GlobalDominion.exe"; Description: "Launch Unity preview"; Flags: nowait postinstall skipifsilent
