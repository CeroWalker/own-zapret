@echo off
setlocal EnableExtensions

set "ZAPRET_DIR=C:\zapret"
set "ZAPRET_BASE_URL=https://raw.githubusercontent.com/bol-van/zapret-win-bundle/master/zapret-winws"
set "INTERACTIVE=0"
set "ISP_PROFILE="

if /I "%~1"=="-h" goto :show_help
if /I "%~1"=="--help" goto :show_help
if "%~1"=="/?" goto :show_help

net session >nul 2>&1
if errorlevel 1 goto :elevate

if "%~1"=="" (
    set "INTERACTIVE=1"
    goto :menu
)

if /I "%~1"=="install" (
    if not "%~2"=="" set "ISP_PROFILE=%~2"
    goto :do_install
)
if /I "%~1"=="uninstall" goto :do_uninstall
if /I "%~1"=="status" goto :do_status

echo [HATA] Bilinmeyen arguman: %~1
call :print_usage
exit /b 1

:elevate
echo [INFO] Yonetici yetkisi gerekiyor, UAC ile yeniden baslatiliyor...
set "ZAPRET_BAT=%~f0"
set "ZAPRET_ARGS=%*"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$q=[char]34; if ($env:ZAPRET_ARGS) { $a='/c '+$q+$q+$env:ZAPRET_BAT+$q+' '+$env:ZAPRET_ARGS+$q } else { $a='/c '+$q+$q+$env:ZAPRET_BAT+$q+$q }; Start-Process -FilePath 'cmd.exe' -ArgumentList $a -Verb RunAs"
if errorlevel 1 exit /b 1
exit /b 0

:show_help
call :print_usage
exit /b 0

:print_usage
echo Kullanim: %~nx0 [install [superonline^|tt^|vodafone]^|uninstall^|status]
goto :eof

:menu
echo.
echo === Zapret Kurulum Yoneticisi ^(Windows^) ===
echo [1] Kur ve Baslat
echo [2] Kaldir
echo [3] Durum Kontrolu
echo [4] Cikis
set "CHOICE="
set /p "CHOICE=Seciminiz [1-4]: "
if "%CHOICE%"=="1" goto :do_install
if "%CHOICE%"=="2" goto :do_uninstall
if "%CHOICE%"=="3" goto :do_status
if "%CHOICE%"=="4" (
    echo [INFO] Cikis yapiliyor.
    exit /b 0
)
echo [HATA] Gecersiz secim: %CHOICE%
pause
exit /b 1

:stop_and_delete_services
sc stop zapret >nul 2>&1
taskkill /F /IM winws.exe >nul 2>&1
timeout /t 1 /nobreak >nul
sc delete zapret >nul 2>&1
sc stop WinDivert >nul 2>&1
timeout /t 1 /nobreak >nul
sc delete WinDivert >nul 2>&1
timeout /t 1 /nobreak >nul
goto :eof

:select_isp
if /I "%ISP_PROFILE%"=="superonline" goto :eof
if /I "%ISP_PROFILE%"=="tt" goto :eof
if /I "%ISP_PROFILE%"=="vodafone" (
    set "ISP_PROFILE=tt"
    goto :eof
)
if not "%ISP_PROFILE%"=="" (
    echo [HATA] Gecersiz ISP profili: %ISP_PROFILE% ^(Desteklenenler: superonline, tt, vodafone^)
    goto :fail
)
if "%INTERACTIVE%"=="0" (
    set "ISP_PROFILE=superonline"
    goto :eof
)
echo.
echo === ISP ^(Internet Servis Saglayici^) Secimi ===
echo [1] Superonline / Genel ^(Varsayilan^)
echo [2] Turk Telekom / Vodafone
set "ISP_CHOICE="
set /p "ISP_CHOICE=Seciminiz [1-2] (Varsayilan: 1): "
if "%ISP_CHOICE%"=="" set "ISP_CHOICE=1"
if "%ISP_CHOICE%"=="1" (
    set "ISP_PROFILE=superonline"
    goto :eof
)
if "%ISP_CHOICE%"=="2" (
    set "ISP_PROFILE=tt"
    goto :eof
)
echo [HATA] Gecersiz ISP secimi: %ISP_CHOICE%
goto :fail

:do_install
call :select_isp
if errorlevel 1 exit /b 1
echo [INFO] Secilen ISP profili: %ISP_PROFILE%
echo [INFO] Eski zapret ve WinDivert servisleri durdurulup siliniyor ^(varsa^)...
call :stop_and_delete_services

if not exist "%ZAPRET_DIR%" (
    mkdir "%ZAPRET_DIR%"
    if errorlevel 1 (
        echo [HATA] %ZAPRET_DIR% dizini olusturulamadi!
        goto :fail
    )
)

echo [INFO] Zapret Windows dosyalari indiriliyor...
for %%F in (winws.exe WinDivert.dll WinDivert64.sys cygwin1.dll) do (
    echo [INFO] Indiriliyor: %%F
    powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -Uri '%ZAPRET_BASE_URL%/%%F' -OutFile '%ZAPRET_DIR%\%%F' -UseBasicParsing"
    if errorlevel 1 (
        echo [HATA] %%F indirilemedi! Internet baglantinizi veya Windows Defender ayarlarinizi kontrol edin.
        goto :fail
    )
    if not exist "%ZAPRET_DIR%\%%F" (
        echo [HATA] Indirilen dosya bulunamadi: %ZAPRET_DIR%\%%F
        goto :fail
    )
)

echo [INFO] %ZAPRET_DIR%\hosts.txt olusturuluyor...
(
    echo instagram.com
    echo cdninstagram.com
    echo x.com
    echo twitter.com
    echo twimg.com
    echo t.co
    echo discord.com
    echo discord.gg
    echo discord.media
    echo discordapp.com
    echo discordapp.net
    echo discord.store
    echo gateway.discord.gg
    echo roblox.com
    echo rbxcdn.com
    echo wattpad.com
    echo youtube.com
    echo googlevideo.com
    echo youtube-ui.l.google.com
    echo ytimg.com
    echo torproject.org
    echo proton.me
    echo protonvpn.com
    echo windscribe.com
    echo pastebin.com
    echo 4chan.org
    echo 4channel.org
    echo 4cdn.org
    echo radio.garden
) > "%ZAPRET_DIR%\hosts.txt"
if errorlevel 1 (
    echo [HATA] %ZAPRET_DIR%\hosts.txt yazilamadi!
    goto :fail
)

echo [INFO] Windows zapret servisi olusturuluyor ^(%ISP_PROFILE%^)...
if /I "%ISP_PROFILE%"=="tt" (
    sc create zapret binPath= "\"C:\zapret\winws.exe\" --wf-tcp=80,443 --wf-udp=443,50000-65535 --filter-tcp=80 --dpi-desync=fake,multisplit --dpi-desync-split-pos=2 --dpi-desync-fooling=badseq --dpi-desync-badseq-increment=0 --hostlist=\"C:\zapret\hosts.txt\" --new --filter-tcp=443 --dpi-desync=fake,multisplit --dpi-desync-split-pos=2,midsld --dpi-desync-fooling=badseq --dpi-desync-badseq-increment=0 --hostlist=\"C:\zapret\hosts.txt\" --new --filter-udp=443 --dpi-desync=fake --dpi-desync-repeats=6 --hostlist=\"C:\zapret\hosts.txt\" --new --filter-udp=50000-65535 --filter-l7=discord,stun --dpi-desync=fake --dpi-desync-repeats=6" DisplayName= "Zapret DPI Bypass" start= auto
) else (
    sc create zapret binPath= "\"C:\zapret\winws.exe\" --wf-tcp=80,443 --wf-udp=443,50000-65535 --filter-tcp=80 --dpi-desync=fake --dpi-desync-fooling=badseq --dpi-desync-badseq-increment=0 --hostlist=\"C:\zapret\hosts.txt\" --new --filter-tcp=443 --dpi-desync=fake --dpi-desync-fooling=badseq --dpi-desync-badseq-increment=0 --hostlist=\"C:\zapret\hosts.txt\" --new --filter-udp=443 --dpi-desync=fake --dpi-desync-repeats=3 --hostlist=\"C:\zapret\hosts.txt\" --new --filter-udp=50000-65535 --filter-l7=discord,stun --dpi-desync=fake --dpi-desync-repeats=3" DisplayName= "Zapret DPI Bypass" start= auto
)
if errorlevel 1 (
    echo [HATA] zapret servisi olusturulamadi!
    goto :fail
)

sc description zapret "Zapret DPI Bypass Servisi" >nul 2>&1

echo [INFO] Windows zapret servisi baslatiliyor...
sc start zapret
if errorlevel 1 (
    echo [HATA] zapret servisi baslatilamadi!
    goto :fail
)

timeout /t 2 /nobreak >nul
sc query zapret | findstr /I "RUNNING" >nul 2>&1
if errorlevel 1 (
    echo [HATA] Windows Zapret servisi RUNNING durumuna gecemedi:
    sc query zapret
    goto :fail
)
echo [INFO] Windows Zapret servisi basariyla baslatildi ^(RUNNING - ISP: %ISP_PROFILE%^).
if /I "%ISP_PROFILE%"=="tt" (
    echo [WARN] Turk Telekom DNS zehirlemesi yapiyorsa ag/tarayici DNS ayarini 1.1.1.1 / 8.8.8.8 veya DoH yapin.
)

goto :done

:do_uninstall
echo [INFO] Windows Zapret kaldiriliyor...
call :stop_and_delete_services
cd /d "%SystemRoot%"
if exist "%ZAPRET_DIR%" (
    rmdir /S /Q "%ZAPRET_DIR%"
)
echo [INFO] Windows Zapret, WinDivert servisleri ve %ZAPRET_DIR% kaldirildi.
goto :done

:do_status
echo [INFO] Windows Zapret servis durumu:
sc query zapret
echo.
echo [INFO] winws.exe surec durumu:
tasklist /FI "IMAGENAME eq winws.exe"
goto :done

:done
if "%INTERACTIVE%"=="1" pause
exit /b 0

:fail
if "%INTERACTIVE%"=="1" pause
exit /b 1
