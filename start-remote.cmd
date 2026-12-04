@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
set "lan_only="
set "no_pause="
set "result=0"
:args
if "%~1"=="" goto run
if /i "%~1"=="--lan" (set "lan_only=1"& shift& goto args)
if /i "%~1"=="--no-pause" (set "no_pause=1"& shift& goto args)
echo 用法：start-remote.cmd [--lan] [--no-pause]
if /i "%~1"=="--help" exit /b 0
exit /b 2

:run
echo [Sunshine] 检查电脑端串流服务...
call :wait_host 0
if not errorlevel 1 goto host_ready
sc.exe query SunshineService >nul 2>&1
if errorlevel 1 goto portable
call :ensure_service SunshineService
if errorlevel 1 goto host_failed
goto wait_sunshine

:portable
if not defined SUNSHINE_EXE if exist "%LOCALAPPDATA%\Programs\Sunshine-LAN\Sunshine\sunshine.exe" set "SUNSHINE_EXE=%LOCALAPPDATA%\Programs\Sunshine-LAN\Sunshine\sunshine.exe"
if not defined SUNSHINE_EXE set "SUNSHINE_EXE=%ProgramFiles%\Sunshine\sunshine.exe"
if not exist "%SUNSHINE_EXE%" (
  echo 找不到 Sunshine。请先按 README 安装，使用便携版时也可以设置 SUNSHINE_EXE。
  goto host_failed
)
rem Serialize the process check and launch when two copies are double-clicked.
powershell.exe -NoProfile -Command ^
  "$ErrorActionPreference='Stop'; $lock=[Threading.Mutex]::new($false,'Local\SunshinePortableStart');" ^
  "try { try { $owned=$lock.WaitOne(10000) } catch [Threading.AbandonedMutexException] { $owned=$true };" ^
  "if (-not $owned) { throw 'Another launcher is still starting Sunshine.' };" ^
  "if (-not (Get-Process sunshine -ErrorAction SilentlyContinue)) {" ^
  "$exe=(Get-Item -LiteralPath $env:SUNSHINE_EXE).FullName; $dir=Split-Path -LiteralPath $exe; $cfg=Join-Path $dir 'config\sunshine.conf';" ^
  "if (-not (Test-Path -LiteralPath $cfg)) { [void][IO.Directory]::CreateDirectory((Split-Path -LiteralPath $cfg)); [IO.File]::WriteAllLines($cfg,@('origin_web_ui_allowed = pc','upnp = disabled')) };" ^
  "Start-Process -FilePath $exe -WorkingDirectory $dir -ArgumentList ('{0}{1}{0}' -f [char]34,$cfg) -WindowStyle Hidden }" ^
  "} catch { Write-Host $_.Exception.Message; exit 1 } finally { if ($owned) { $lock.ReleaseMutex() }; $lock.Dispose() }"
if errorlevel 1 goto host_failed

:wait_sunshine
echo 等待桌面捕获和视频编码器初始化...
call :wait_host 75
if errorlevel 1 goto host_failed
:host_ready
echo Sunshine 已就绪。本机设置和首次配对：https://localhost:47990/
if defined lan_only goto lan_address
echo [Tailscale] 检查跨网连接...
call :ensure_service Tailscale
if errorlevel 1 goto network_failed
set "TSCLI=%ProgramFiles%\Tailscale\tailscale.exe"
if not exist "%TSCLI%" for %%I in (tailscale.exe) do set "TSCLI=%%~$PATH:I"
if not defined TSCLI goto network_failed
if not exist "%TSCLI%" goto network_failed
call :tail_state
if not errorlevel 1 goto address
if errorlevel 3 goto network_failed
echo 正在连接 Tailscale。如提示登录，请在电脑浏览器打开程序给出的网址。
"%TSCLI%" up --timeout=90s
if errorlevel 1 goto network_failed
call :tail_state
if errorlevel 1 goto network_failed
:address
echo 在平板打开 Tailscale，再到 Moonlight 点“＋”，填写下面的电脑地址：
"%TSCLI%" ip -4
if errorlevel 1 goto network_failed
goto done

:lan_address
echo 在 Moonlight 点“＋”，填平板所在局域网对应的电脑 IPv4 地址：
powershell.exe -NoProfile -Command "Get-NetIPConfiguration -All | Where-Object { $_.NetAdapter.Status -eq 'Up' -and $_.IPv4Address -and $_.InterfaceAlias -ne 'Tailscale' } | Select-Object InterfaceAlias,@{n='IPv4';e={$_.IPv4Address.IPAddress -join ', '}} | Format-Table -AutoSize"
goto done

:host_failed
echo Sunshine 未就绪。请检查是否已安装、是否使用默认端口 47989，以及 Sunshine 日志。
set "result=1"
goto done
:network_failed
echo Sunshine 已就绪，Tailscale 尚未就绪。请检查安装、登录状态或设备审批，然后重试。
set "result=1"
:done
if not defined no_pause pause
exit /b %result%

:ensure_service
set "REMOTE_SERVICE=%~1"
powershell.exe -NoProfile -Command ^
  "$ErrorActionPreference='Stop'; try { $s=Get-Service -Name $env:REMOTE_SERVICE;" ^
  "if ($s.Status -ne 'Running') { if ($s.Status -ne 'StartPending') { try { Start-Service -InputObject $s } catch {" ^
  "$p=Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\sc.exe') -ArgumentList @('start',$s.Name) -Verb RunAs -WindowStyle Hidden -PassThru -Wait;" ^
  "if ($p.ExitCode -notin 0,1056) { throw ('Service start failed: '+$p.ExitCode) } } }; $s.WaitForStatus('Running',[TimeSpan]::FromSeconds(25)) }; exit 0" ^
  "} catch { Write-Host $_.Exception.Message; exit 1 }"
exit /b %errorlevel%

:wait_host
set "REMOTE_WAIT=%~1"
powershell.exe -NoProfile -Command ^
  "$end=[DateTime]::UtcNow.AddSeconds([int]$env:REMOTE_WAIT); do { $response=$null; try {" ^
  "$req=[Net.HttpWebRequest]::Create('http://127.0.0.1:47989/serverinfo'); $req.Proxy=$null; $req.Timeout=1500;" ^
  "$response=$req.GetResponse(); $xml=[xml]::new(); $xml.XmlResolver=$null; $xml.Load($response.GetResponseStream());" ^
  "if ($xml.root.hostname -and $xml.root.appversion -and $xml.root.GfeVersion) { exit 0 }" ^
  "} catch {} finally { if ($response) { $response.Close() } }; if ([DateTime]::UtcNow -ge $end) { break }; Start-Sleep -Seconds 1 } while ($true); exit 1"
exit /b %errorlevel%

:tail_state
powershell.exe -NoProfile -Command ^
  "try { $end=[DateTime]::UtcNow.AddSeconds(10); do { $state=(& $env:TSCLI status --json | Out-String | ConvertFrom-Json).BackendState;" ^
  "switch ($state) { 'Running' { exit 0 }; 'NeedsLogin' { exit 2 }; 'Stopped' { exit 2 }; 'NeedsMachineAuth' { Write-Host 'Tailscale: device approval required.'; exit 3 } };" ^
  "Start-Sleep -Milliseconds 500 } while ([DateTime]::UtcNow -lt $end); Write-Host ('Tailscale: '+$state); exit 3 } catch { Write-Host $_.Exception.Message; exit 3 }"
exit /b %errorlevel%
