; SYNAPSE - Windows installer (Inno Setup 6).
;
; Build the app first, then compile this script from the repo root:
;   flutter build windows --release
;   iscc /DAppVersion=<X.Y.Z from pubspec.yaml> windows\installer\synapse.iss
; The version has no default here: pubspec.yaml `version:` is its only source, and both
; workflows (build.yml, release.yml) pass it.
; The setup file lands in build\installer\SYNAPSE-Setup-<version>.exe.
; Keep AppId fixed forever: Windows uses it to recognise upgrades and the uninstaller.
;
; The C++ runtime DLLs are already copied next to SYNAPSE.exe by CMake, so the
; app runs without any extra install. As a second safety net, drop Microsoft's
; vc_redist.x64.exe (https://aka.ms/vs/17/release/vc_redist.x64.exe) into
; windows\installer\redist\ before compiling; setup then installs it only on
; PCs that lack it. Without that file the script still compiles.

#ifndef AppVersion
  #error Pass the version from pubspec.yaml: iscc /DAppVersion=X.Y.Z windows\installer\synapse.iss
#endif
#define AppName "SYNAPSE"
#define AppExe "SYNAPSE.exe"
#define AppPublisher "SYNAPSE"
#define BuildDir "..\..\build\windows\x64\runner\Release"
#define VCRedist "redist\vc_redist.x64.exe"

[Setup]
AppId={{6F3C2B1A-8E4D-4C7A-9B2F-5A1D3E7C9B40}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
VersionInfoVersion={#AppVersion}
VersionInfoProductName={#AppName}
VersionInfoDescription={#AppName} Setup
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=..\..\build\installer
OutputBaseFilename=SYNAPSE-Setup-{#AppVersion}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
PrivilegesRequiredOverridesAllowed=dialog
CloseApplications=yes
; Flutter desktop supports Windows 10 and 11 (64-bit) only.
MinVersion=10.0
SetupLogging=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "arabic"; MessagesFile: "compiler:Languages\Arabic.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
#ifexist AddBackslash(SourcePath) + VCRedist
Source: "{#VCRedist}"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: VCRedistNeeded
#endif

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\{cm:UninstallProgram,{#AppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
#ifexist AddBackslash(SourcePath) + VCRedist
Filename: "{tmp}\vc_redist.x64.exe"; Parameters: "/install /quiet /norestart"; StatusMsg: "Installing Microsoft Visual C++ runtime..."; Flags: waituntilterminated; Check: VCRedistNeeded
#endif
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
// True when the machine-wide VC++ 2015-2022 x64 runtime is missing. Only
// checked in admin installs; a per-user install relies on the bundled DLLs.
function VCRedistNeeded: Boolean;
var
  Installed: Cardinal;
begin
  Result := False;
  if not IsAdminInstallMode then
    Exit;
  if RegQueryDWordValue(HKLM64, 'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64', 'Installed', Installed) then
    Result := Installed <> 1
  else
    Result := True;
end;
