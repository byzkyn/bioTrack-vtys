@echo off
setlocal
cd /d "%~dp0uygulama"

echo BioTrack baslatiliyor...
echo.

if not exist ".env" (
  echo HATA: .env dosyasi bulunamadi.
  echo .env.example dosyasini .env olarak kopyalayip DB_PASSWORD alanini doldurun.
  pause
  exit /b 1
)

REM Var olan sanal ortam bozuk veya eski klasor yoluna bagliysa yeniden olustur.
if exist ".venv\Scripts\python.exe" (
  ".venv\Scripts\python.exe" --version >nul 2>&1
  if errorlevel 1 (
    echo Eski sanal ortam bozuk gorunuyor. Yeniden olusturuluyor...
    rmdir /s /q ".venv"
  )
)

if not exist ".venv\Scripts\python.exe" (
  echo Python sanal ortami olusturuluyor...
  where py >nul 2>nul
  if not errorlevel 1 (
    py -3 -m venv .venv
  ) else (
    python -m venv .venv
  )
)

if not exist ".venv\Scripts\python.exe" (
  echo HATA: Python sanal ortami olusturulamadi.
  echo Python 3 kurulumunu kontrol edin.
  pause
  exit /b 1
)

echo Gerekli paketler kontrol ediliyor...
".venv\Scripts\python.exe" -m ensurepip --upgrade
if errorlevel 1 (
  echo HATA: pip hazirlanamadi.
  pause
  exit /b 1
)

".venv\Scripts\python.exe" -m pip install -r requirements.txt
if errorlevel 1 (
  echo HATA: Python paketleri yuklenemedi. Internet baglantisini ve Python kurulumunu kontrol edin.
  pause
  exit /b 1
)

echo.
echo BioTrack baslatiliyor. Tarayicida http://127.0.0.1:5000 adresini acin.
echo Bu pencereyi uygulamayi kapatana kadar acik tutun.
echo.
".venv\Scripts\python.exe" app.py
pause
