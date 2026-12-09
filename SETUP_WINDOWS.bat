@echo off
setlocal
where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter is not installed or is not on PATH.
  echo Install Flutter stable and Android Studio, then rerun this file.
  pause
  exit /b 1
)
flutter --version
if not exist android\app\src\main\AndroidManifest.xml (
  echo Generating Android platform folder...
  flutter create . --platforms=android
)
flutter pub get
if errorlevel 1 goto fail
flutter run
exit /b 0
:fail
echo Flutter setup failed. Check the error above and run flutter doctor.
pause
exit /b 1
