; A small 32-bit Windows installer for the VM tests (test/vm-smoke.sh, nsis.*).
; Built on the host by test/run-vm-tests.sh with makensis (Ubuntu package nsis).
Unicode true
!include MUI2.nsh
Name "Spirit Test App"
OutFile "Spirit Test Setup.exe"
InstallDir "$PROGRAMFILES\Spirit Test App"
RequestExecutionLevel admin
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_LANGUAGE "English"
Section
  SetOutPath "$INSTDIR"
  CopyFiles "$SYSDIR\notepad.exe" "$INSTDIR\testapp.exe"
  FileOpen $0 "$INSTDIR\installed.txt" w
  FileWrite $0 "ok"
  FileClose $0
  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateDirectory "$SMPROGRAMS\Spirit Test App"
  CreateShortcut "$SMPROGRAMS\Spirit Test App\Spirit Test App.lnk" "$INSTDIR\testapp.exe"
  CreateShortcut "$DESKTOP\Spirit Test App.lnk" "$INSTDIR\testapp.exe"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpiritTest" "DisplayName" "Spirit Test App"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpiritTest" "UninstallString" "$INSTDIR\uninstall.exe"
SectionEnd
Section "Uninstall"
  ; Like real uninstallers: its shortcuts go too. Spirit OS then drops the
  ; menu and desktop entries that Wine made from them (checked by nsis.gone).
  Delete "$DESKTOP\Spirit Test App.lnk"
  RMDir /r "$SMPROGRAMS\Spirit Test App"
  RMDir /r "$INSTDIR"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpiritTest"
SectionEnd
