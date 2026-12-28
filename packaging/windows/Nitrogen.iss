#define MyAppName "Nitrogen"
#ifndef MyAppVersion
  #error Pass the version from CMakeLists.txt with /DMyAppVersion=
#endif
#define MyAppPublisher "Nitrogen"
#define MyAppExeName "Nitrogen.exe"

[Setup]
AppId={{8D3A3B5E-2C6F-4F0C-9D5D-6A2B1A7E4C11}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
OutputDir=..\..\dist
OutputBaseFilename=Nitrogen-windows-x64-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
SetupIconFile=Nitrogen.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\..\dist\Nitrogen\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Registry]
; Written by the app when "Start with Windows" is on.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "Nitrogen"; Flags: uninsdeletevalue dontcreatekey

[Run]
; Lets another computer on the same network fetch music while Nitrogen sends it. Only an installer with rights may.
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Nitrogen Wi-Fi copy"""; Flags: runhidden; Check: IsAdminInstallMode
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""Nitrogen Wi-Fi copy"" dir=in action=allow program=""{app}\{#MyAppExeName}"" remoteip=localsubnet"; Flags: runhidden; Check: IsAdminInstallMode
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
; Nitrogen passes /RELAUNCH=1 when it updates itself.
Filename: "{app}\{#MyAppExeName}"; Flags: nowait runasoriginaluser; Check: Relaunch

[UninstallRun]
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Nitrogen Wi-Fi copy"""; Flags: runhidden; RunOnceId: "firewall"; Check: IsAdminInstallMode

[Code]
function Relaunch: Boolean;
begin
  Result := WizardSilent and (ExpandConstant('{param:RELAUNCH|0}') = '1');
end;
