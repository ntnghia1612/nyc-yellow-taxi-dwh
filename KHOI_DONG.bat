@echo off
rem Dung va khoi dong Mage (lan dau mat vai phut den vai chuc phut de tai va dung container)
cd /d "%~dp0"
docker info >nul 2>&1
if errorlevel 1 (
  echo Docker Desktop chua chay. Mo Docker Desktop, doi den khi hien Engine running, roi chay lai file nay.
  pause
  exit /b 1
)
docker compose up -d --build
if errorlevel 1 (
  echo Khoi dong that bai. Chup man hinh thong bao o tren de kiem tra.
  pause
  exit /b 1
)
echo.
echo Cho Mage khoi dong khoang 30 giay ...
timeout /t 30 /nobreak >nul
start "" http://localhost:6789
echo Neu trinh duyet chua mo duoc trang, doi them 1 phut roi vao http://localhost:6789
pause
