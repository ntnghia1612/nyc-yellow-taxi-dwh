@echo off
rem Tai 24 file parquet (2024-01 den 2025-12) va taxi_zone_lookup.csv tu NYC TLC vao data\landing
rem File nao da co thi bo qua, nen bi dut mang chi can bam chay lai.
cd /d "%~dp0"
if not exist data\landing mkdir data\landing
set BASE=https://d37ci6vzurychx.cloudfront.net

if not exist "data\landing\taxi_zone_lookup.csv" (
  echo Tai taxi_zone_lookup.csv ...
  curl.exe -L --fail --retry 3 -o "data\landing\taxi_zone_lookup.csv" "%BASE%/misc/taxi_zone_lookup.csv"
)

for %%Y in (2024 2025) do for %%M in (01 02 03 04 05 06 07 08 09 10 11 12) do call :get %%Y-%%M

echo.
set MISSING=0
for %%Y in (2024 2025) do for %%M in (01 02 03 04 05 06 07 08 09 10 11 12) do if not exist "data\landing\yellow_tripdata_%%Y-%%M.parquet" set MISSING=1
if "%MISSING%"=="1" (
  echo CON THIEU FILE. Kiem tra mang roi bam chay lai file nay.
) else (
  echo Da du 24 file parquet.
)
if not exist "data\landing\baseline_month.csv" echo CANH BAO: thieu data\landing\baseline_month.csv
if not exist "data\landing\baseline_loc_month.csv" echo CANH BAO: thieu data\landing\baseline_loc_month.csv
echo.
pause
exit /b 0

:get
if exist "data\landing\yellow_tripdata_%1.parquet" goto :eof
echo Tai thang %1 ...
curl.exe -L --fail --retry 3 -o "data\landing\yellow_tripdata_%1.parquet.part" "%BASE%/trip-data/yellow_tripdata_%1.parquet"
if errorlevel 1 (
  echo Loi khi tai thang %1
  del "data\landing\yellow_tripdata_%1.parquet.part" 2>nul
  goto :eof
)
move /y "data\landing\yellow_tripdata_%1.parquet.part" "data\landing\yellow_tripdata_%1.parquet" >nul
goto :eof
