#define MyAppName "Aqeel Download Manager"
#define MyAppShortName "AqeelDM"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Aqeel"
#define MyAppExeName "aeroget.exe"

[Setup]
AppId={{8B1B679B-72E5-4E7F-A9D4-23F6A9059F4A}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DisableProgramGroupPage=yes
OutputBaseFilename=AqeelDM_Installer_v3
CloseApplications=yes
Compression=lzma
SolidCompression=yes
WizardStyle=modern
SetupIconFile=windows\runner\resources\installer_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "build\windows\x64\runner\Release\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "browser-extension\*"; DestDir: "{app}\browser-extension"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Registry]
; Auto-start on boot
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "{#MyAppShortName}"; ValueData: """{app}\{#MyAppExeName}"" --background"; Flags: uninsdeletevalue

; Protocol Handler
Root: HKCU; Subkey: "Software\Classes\aeroget"; ValueType: string; ValueName: ""; ValueData: "URL:AeroGet Protocol"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\aeroget"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\aeroget\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExeName},0"
Root: HKCU; Subkey: "Software\Classes\aeroget\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExeName}"" ""%1"""

[Run]
; Launch in background after install
Filename: "{app}\{#MyAppExeName}"; Parameters: "--background"; Description: "Launch AqeelDM in Background"; Flags: postinstall nowait runhidden

; Script to install browser extension
Filename: "powershell.exe"; Parameters: "-ExecutionPolicy Bypass -Command ""$extPath = '{app}\browser-extension'; Start-Process 'chrome://extensions'; Start-Sleep -Seconds 1; Start-Process 'explorer.exe' '/select,'\""$extPath\""'"""; Description: "Install Browser Extension (Opens Folder & Chrome)"; Flags: postinstall runascurrentuser nowait

[UninstallDelete]
Type: filesandordirs; Name: "{app}"

[Code]
procedure TaskKill(FileName: String);
var
  ResultCode: Integer;
begin
  Exec('taskkill.exe', '/f /im ' + '"' + FileName + '"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

function InitializeSetup(): Boolean;
begin
  TaskKill('{#MyAppExeName}');
  Result := True;
end;

function InitializeUninstall(): Boolean;
begin
  TaskKill('{#MyAppExeName}');
  Result := True;
end;
