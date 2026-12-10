@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
set "lan_only="
set "no_pause="
set "result=0"
set "doctor="
set "all_addresses="
set "remote_peer="
set "REMOTE_SCRIPT=%~f0"
:args
if "%~1"=="" goto dispatch
if /i "%~1"=="--lan" (set "lan_only=1"& shift& goto args)
if /i "%~1"=="--no-pause" (set "no_pause=1"& shift& goto args)
if /i "%~1"=="--doctor" (set "doctor=1"& shift& goto args)
if /i "%~1"=="--all-addresses" (set "all_addresses=1"& shift& goto args)
if /i "%~1"=="--peer" goto read_peer
:usage
echo 用法：start-remote.cmd [--lan [--all-addresses]] [--doctor [--peer IPv4]] [--no-pause]
if /i "%~1"=="--help" exit /b 0
exit /b 2

:read_peer
shift
if "%~1"=="" goto usage
set "remote_peer=%~1"
shift
goto args

:dispatch
if defined all_addresses if not defined lan_only goto usage
if defined remote_peer if not defined doctor goto usage
if defined remote_peer if defined lan_only goto usage
if not defined doctor goto run
call :wait_host 0
set "host_status=%errorlevel%"
set "remote_mode=Doctor"
goto inspect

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
if not errorlevel 2 goto network_failed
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
set "remote_mode=Lan"
:inspect
call :embedded
set "result=%errorlevel%"
goto done

:host_failed
echo Sunshine 未就绪。请检查是否已安装、是否使用默认端口 47989，以及 Sunshine 日志。
set "result=1"
goto done
:network_failed
echo Sunshine 已就绪，Tailscale 跨网连接尚未就绪。可运行 tailscale status 查看当前状态。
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
set "remote_mode=TailStartup"
:embedded
powershell.exe -NoProfile -Command "$s=[IO.File]::ReadAllText($env:REMOTE_SCRIPT); $m=[regex]::Match($s,'(?m)^::POWERSHELL\r?$'); & ([scriptblock]::Create($s.Substring($m.Index+$m.Length)))"
exit /b %errorlevel%

::POWERSHELL
$ErrorActionPreference = 'Stop'

function Wait-TailscaleStartup {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $previous = ''
    do {
        $json = & $env:TSCLI status --json
        if (!$json) { Write-Host '未能读取 Tailscale 服务状态。请打开 Windows 上的 Tailscale 查看提示。'; return 3 }
        $status = $json | Out-String | ConvertFrom-Json
        $state = $status.BackendState
        switch ($state) {
            'Running'          { return 0 }
            'Stopped'          { return 2 }
            'NeedsLogin'       { return 2 }
            'NeedsMachineAuth' { Write-Host 'Tailscale 需要设备审批。请在管理页批准这台电脑。'; return 3 }
        }
        if ($state -notin 'NoState','Starting') {
            Write-Host "Tailscale 返回状态 [$state]，请查看 Windows 客户端。"
            return 3
        }
        if ($state -ne $previous) {
            Write-Host "Tailscale 状态为 $state，正在等待电脑端就绪（最多 60 秒）..."
            $previous = $state
        }
        if ($timer.Elapsed.TotalSeconds -ge 60) { break }
        Start-Sleep -Seconds 1
    } while ($true)
    Write-Host "等待 60 秒后 Tailscale 仍为 $state。请检查电脑是否已通过校园网认证，并查看 Tailscale 客户端的连接提示。"
    foreach ($message in $status.Health) { Write-Host "Tailscale: $message" }
    return 3
}

function Show-LanAddresses {
    $adapters = Get-NetAdapter -IncludeHidden
    $routes = @(Get-NetRoute -AddressFamily IPv4 | Where-Object DestinationPrefix -eq '0.0.0.0/0')
    $ips = Get-NetIPAddress -AddressFamily IPv4 | Where-Object AddressState -eq Preferred
    $rows = @(foreach ($adapter in $adapters) {
        if ($adapter.Status -ne 'Up') { continue }
        $group = if ($adapter.InterfaceDescription -match 'Wi-Fi Direct|Wireless Hosted Network|无线.*承载网络') {
            '热点候选'
        } elseif ($adapter.HardwareInterface) { '有线 / Wi-Fi' } else { '其他接口' }
        $route = $routes | Where-Object InterfaceIndex -eq $adapter.ifIndex |
            Sort-Object { $_.RouteMetric + $_.InterfaceMetric } | Select-Object -First 1
        $cost = if ($route) { [int]$route.RouteMetric + [int]$route.InterfaceMetric } else { [int]::MaxValue }
        foreach ($ip in $ips) {
            if ($ip.InterfaceIndex -ne $adapter.ifIndex -or $ip.IPAddress -match '^(127\.|169\.254\.|0\.)') { continue }
            [pscustomobject]@{ Group=$group; Cost=$cost; Name=$adapter.Name; IP=$ip.IPAddress }
        }
    })
    foreach ($group in '有线 / Wi-Fi','热点候选','其他接口') {
        $items = @($rows | Where-Object Group -eq $group | Sort-Object Cost,Name,IP)
        if (!$items.Count) { continue }
        if ($group -eq '其他接口' -and !$env:all_addresses) {
            Write-Host "另有 $($items.Count) 个虚拟或其他接口地址。需要时加 --all-addresses 查看。"
            continue
        }
        Write-Host "[$group]"
        foreach ($item in $items) { Write-Host "  $($item.Name)  $($item.IP)" }
    }
    if (!($rows | Where-Object Group -ne '其他接口')) {
        Write-Host '未识别到可用的物理网卡或热点候选。检查 Wi-Fi、网线或移动热点；桥接和虚拟网卡用户可加 --all-addresses。'
        if (!$env:all_addresses -or !$rows.Count) { return $false }
    }
    Write-Host '同路由器选电脑的有线或 Wi-Fi 地址。连 Windows 热点时，在安卓 Wi-Fi 详情里核对网关。'
    return $true
}

function Test-TabletPath {
    $cli = Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe'
    if (!(Test-Path -LiteralPath $cli)) { $cli = (Get-Command tailscale.exe -ErrorAction SilentlyContinue).Source }
    if (!$cli) { Write-Host '电脑未找到 Tailscale。跨网使用时先安装 Windows 客户端。'; return 1 }
    $raw = & $cli status --json
    if ($LASTEXITCODE -ne 0 -or !$raw) { Write-Host '电脑无法读取 Tailscale 状态。请打开 Windows 上的 Tailscale，检查服务。'; return 1 }
    $state = $raw | Out-String | ConvertFrom-Json
    Write-Host "[电脑 Tailscale] $($state.BackendState)"
    if ($state.BackendState -ne 'Running') {
        if ($state.BackendState -eq 'NeedsMachineAuth') { Write-Host '请在 Tailscale 管理页批准这台电脑。' }
        elseif ($state.BackendState -in 'NoState','Starting') {
            Write-Host '电脑端尚在初始化。启动脚本会等待就绪；持续停在此处时，请检查校园网认证和 Tailscale 客户端提示。'
            foreach ($message in $state.Health) { Write-Host "Tailscale: $message" }
        }
        else { Write-Host '在 Windows 打开 Tailscale，确认已登录并连接。' }
        return 1
    }
    $hostIP = $state.Self.TailscaleIPs | Where-Object { $_ -notmatch ':' } | Select-Object -First 1
    if (!$hostIP) { Write-Host '电脑尚无 Tailscale IPv4。请在 Windows 检查账号和连接状态。'; return 1 }
    Write-Host "安卓 Moonlight 添加的电脑地址：$hostIP"
    Write-Host "在安卓浏览器打开 http://${hostIP}:47989/serverinfo ，看到 XML 表示安卓能访问电脑的发现接口。"
    $tablets = @($state.Peer.PSObject.Properties.Value | Where-Object { $_ -and $_.OS -eq 'android' })
    if ($env:remote_peer) {
        $tablets = @($tablets | Where-Object { $_.TailscaleIPs -contains $env:remote_peer })
        if (!$tablets.Count) { Write-Host '给定地址未匹配列表中的安卓设备。请核对安卓 Tailscale 首页显示的 IPv4。'; return 1 }
    }
    if (!$tablets.Count) { Write-Host '列表中没有安卓设备。请在安卓端打开 Tailscale，连接同一网络并确认两端相互可见。'; return 1 }
    if ($tablets.Count -gt 1) {
        Write-Host '有多台安卓设备。请选本次使用的那台，运行 start-remote.cmd --doctor --peer 它的IPv4'
        foreach ($tablet in $tablets) { Write-Host "  $($tablet.HostName)  $($tablet.TailscaleIPs -notmatch ':' -join ', ')  Online=$($tablet.Online)" }
        return 1
    }
    $tablet = $tablets[0]
    $ip = $tablet.TailscaleIPs | Where-Object { $_ -notmatch ':' } | Select-Object -First 1
    if (!$ip) { Write-Host '所选设备没有 IPv4。请核对安卓 Tailscale 连接状态。'; return 1 }
    Write-Host "[安卓] $($tablet.HostName)  $ip"
    if (!$tablet.Online) { Write-Host 'Tailscale 当前报告安卓离线。请在安卓端打开 Tailscale 并连接，然后重试。'; return 1 }
    $samples = @(& {
        # Windows PowerShell 5.1 wraps native stderr as an ErrorRecord, even after an earlier pong.
        $ErrorActionPreference = 'Continue'
        & $cli ping --c 3 --until-direct=false --timeout=2s $ip 2>&1
    })
    $answers = 0
    foreach ($sample in $samples) {
        $line = [string]$sample
        if ($line -notmatch '^pong from .+ via (.+) in (\S+)\s*$') { continue }
        $via = $Matches[1]; $duration = $Matches[2]
        $path = if ($via -match '^DERP\(') { "中继 $via" }
            elseif ($via -match '^peer-relay|^relay') { '设备中继' }
            elseif ($via -match '^(\d{1,3}(\.\d{1,3}){3}|\[[0-9a-f:%\.]+\]):\d+$') { '直连' }
            else { '其他路径（可用 tailscale ping 查看原始路径）' }
        $answers++
        Write-Host "  $answers. $path  往返 $duration"
    }
    if (!$answers) { Write-Host '本轮没有可识别的往返回应。请保持安卓 Tailscale 在线，并用安卓浏览器测试上面的地址。'; return 1 }
    Write-Host "收到 $answers/3 次回应。若仍提示防火墙，先从安卓打开上面的地址，再在 Moonlight 里试 Desktop。"
    if ($answers -lt 3) { Write-Host '本轮探测不完整，切换 Wi-Fi 或热点后可重测。'; return 1 }
    return 0
}

try {
    if ($env:remote_mode -eq 'TailStartup') { exit (Wait-TailscaleStartup) }
    if ($env:remote_mode -eq 'Lan') { if (Show-LanAddresses) { exit 0 }; exit 1 }
    if ($env:remote_peer -and $env:remote_peer -notmatch '^(\d{1,3}\.){3}\d{1,3}$') { Write-Host '--peer 需要安卓设备的 IPv4 地址。'; exit 2 }
    [ipaddress]$parsedPeer = $null
    if ($env:remote_peer -and !([ipaddress]::TryParse($env:remote_peer, [ref]$parsedPeer))) { Write-Host '--peer 需要有效的 IPv4 地址。'; exit 2 }
    Write-Host '连接诊断（只读）'
    try {
        $service = Get-CimInstance Win32_Service -Filter "Name='SunshineService'"
        if (!$service -or $service.State -ne 'Running') {
            Write-Host '[Windows 锁屏] Sunshine 服务未运行。若锁屏后画面停住，请查看 v1.1.1 服务迁移说明。'
        } elseif ($env:host_status -eq '0') {
            $listeners = Get-NetTCPConnection -LocalPort 47989 -State Listen
            $hosts = Get-CimInstance Win32_Process -Filter "Name='sunshine.exe'"
            $managed = $hosts | Where-Object { $_.ParentProcessId -eq $service.ProcessId -and $_.ProcessId -in $listeners.OwningProcess }
            if ($managed) { Write-Host '[Windows 锁屏] Sunshine 服务正在托管串流主机。' }
            else { Write-Host '[Windows 锁屏] 服务已运行，但无法确认当前串流主机由它启动。请检查是否同时运行了便携版。' }
        } else { Write-Host '[Windows 锁屏] Sunshine 服务已运行，正在等待主机接口就绪。' }
    } catch { Write-Host '[Windows 锁屏] 无法读取服务或进程信息，可在 services.msc 查看 SunshineService。' }
    if ($env:host_status -eq '0') { Write-Host '[电脑 Sunshine] 本机发现接口已就绪。' }
    else { Write-Host '[电脑 Sunshine] 本机发现接口无有效响应。请双击脚本启动 Sunshine，并核对默认端口 47989。' }
    if ($env:lan_only) {
        $ready = Show-LanAddresses
        Write-Host '用安卓浏览器打开 http://电脑局域网地址:47989/serverinfo 核对发现接口，再试 Moonlight。'
        if (!$ready) { exit 1 }
    } else {
        $status = Test-TabletPath
        if ($status -ne 0) { exit $status }
    }
    if ($env:host_status -ne '0') { exit 1 }
    exit 0
} catch {
    Write-Host "检查未完成：$($_.Exception.Message)"
    exit 1
}
