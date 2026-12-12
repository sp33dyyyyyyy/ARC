; Impact Lab Windows installer (NSIS 3). Build on any OS:
;   makensis -DVERSION=0.5.0 -DSRC=<folder with ImpactLab.exe, ImpactLab.console.exe, README-WINDOWS.txt> -DOUT=<setup.exe> tools/installer.nsi
; Per-user install (no administrator prompt). Saves in %APPDATA%\Godot\app_userdata\Impact Lab are NOT removed on uninstall.
Unicode true
!ifndef VERSION
  !define VERSION "0.5.0"
!endif
!ifndef SRC
  !define SRC "build\windows"
!endif
!ifndef OUT
  !define OUT "ImpactLab-${VERSION}-Setup.exe"
!endif

!define APP "Impact Lab"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\ImpactLab"

Name "${APP} ${VERSION}"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\${APP}"
InstallDirRegKey HKCU "Software\ImpactLab" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 64

!include "MUI2.nsh"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\ImpactLab.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Start ${APP}"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "FileDescription" "${APP} setup"

Section "Install"
  SetOutPath "$INSTDIR"
  File "${SRC}\ImpactLab.exe"
  File "${SRC}\ImpactLab.console.exe"
  File "${SRC}\README-WINDOWS.txt"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\${APP}"
  CreateShortcut "$SMPROGRAMS\${APP}\${APP}.lnk" "$INSTDIR\ImpactLab.exe"
  CreateShortcut "$SMPROGRAMS\${APP}\${APP} (with log window).lnk" "$INSTDIR\ImpactLab.console.exe"
  CreateShortcut "$SMPROGRAMS\${APP}\Uninstall ${APP}.lnk" "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\${APP}.lnk" "$INSTDIR\ImpactLab.exe"
  WriteRegStr HKCU "Software\ImpactLab" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\ImpactLab.exe"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\ImpactLab.exe"
  Delete "$INSTDIR\ImpactLab.console.exe"
  Delete "$INSTDIR\README-WINDOWS.txt"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${APP}\*.lnk"
  RMDir "$SMPROGRAMS\${APP}"
  Delete "$DESKTOP\${APP}.lnk"
  DeleteRegKey HKCU "${UNKEY}"
  DeleteRegKey HKCU "Software\ImpactLab"
SectionEnd
