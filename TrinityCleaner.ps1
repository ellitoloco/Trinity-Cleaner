<# 
Trinity Cleaner
A safe Windows cleanup CLI with interactive and automated modes.
#>

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('Interactive', 'Analyze', 'Quick', 'Deep', 'Browsers', 'RecycleBin', 'Network', 'Help')]
    [string]$Mode = 'Interactive',

    [switch]$DryRun,
    [switch]$Yes,
    [switch]$NoColor,
    [string]$LogPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$script:AppName = 'Trinity Cleaner'
$script:Version = '1.0.0'
$script:IsAdmin = $false
$script:LogFile = $null
$script:Summary = [ordered]@{
    BytesPotential = 0L
    BytesFreed     = 0L
    FilesPotential = 0L
    FilesRemoved   = 0L
    Skipped        = 0L
    Warnings       = 0L
}

function Initialize-TrinityCleaner {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    $script:IsAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    if ([string]::IsNullOrWhiteSpace($LogPath)) {
        $logDirectory = Join-Path $PSScriptRoot 'logs'
        if (-not (Test-Path -LiteralPath $logDirectory)) {
            New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
        }

        $timestamp = Get-Date -Format 'yyyyMMdd-HHmmssfff'
        $script:LogFile = Join-Path $logDirectory "trinity-cleaner-$timestamp-$PID.log"
    }
    else {
        $parent = Split-Path -Parent $LogPath
        if ($parent -and -not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }

        $script:LogFile = $LogPath
    }
}

function Write-Status {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet('Info', 'Success', 'Warning', 'Error', 'Action')]
        [string]$Level = 'Info'
    )

    $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "[$stamp] [$Level] $Message"
    Add-Content -LiteralPath $script:LogFile -Value $line

    if ($NoColor) {
        Write-Host $line
        return
    }

    $color = switch ($Level) {
        'Success' { 'Green' }
        'Warning' { 'Yellow' }
        'Error'   { 'Red' }
        'Action'  { 'Cyan' }
        default   { 'Gray' }
    }

    Write-Host $line -ForegroundColor $color
}

function Format-Bytes {
    param([long]$Bytes)

    if ($Bytes -ge 1TB) { return '{0:N2} TB' -f ($Bytes / 1TB) }
    if ($Bytes -ge 1GB) { return '{0:N2} GB' -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return '{0:N2} MB' -f ($Bytes / 1MB) }
    if ($Bytes -ge 1KB) { return '{0:N2} KB' -f ($Bytes / 1KB) }
    return "$Bytes B"
}

function New-Stats {
    param(
        [long]$Bytes = 0,
        [long]$Files = 0
    )

    [pscustomobject]@{
        Bytes = $Bytes
        Files = $Files
    }
}

function Add-Summary {
    param(
        [long]$PotentialBytes = 0,
        [long]$FreedBytes = 0,
        [long]$PotentialFiles = 0,
        [long]$RemovedFiles = 0
    )

    $script:Summary.BytesPotential += $PotentialBytes
    $script:Summary.BytesFreed += $FreedBytes
    $script:Summary.FilesPotential += $PotentialFiles
    $script:Summary.FilesRemoved += $RemovedFiles
}

function Reset-Summary {
    $script:Summary = [ordered]@{
        BytesPotential = 0L
        BytesFreed     = 0L
        FilesPotential = 0L
        FilesRemoved   = 0L
        Skipped        = 0L
        Warnings       = 0L
    }
}

function Add-Warning {
    param([string]$Message)

    $script:Summary.Warnings++
    Write-Status -Level Warning -Message $Message
}

function Add-Skipped {
    param([string]$Message)

    $script:Summary.Skipped++
    Write-Status -Level Warning -Message $Message
}

function Test-SafeCleanupPath {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $false
    }

    try {
        $resolved = (Resolve-Path -LiteralPath $Path -ErrorAction Stop).Path
    }
    catch {
        return $false
    }

    $fullPath = [System.IO.Path]::GetFullPath($resolved).TrimEnd('\')
    $root = [System.IO.Path]::GetPathRoot($fullPath).TrimEnd('\')

    if ($fullPath.Length -le 8 -or $fullPath -ieq $root) {
        return $false
    }

    $dangerousExactPaths = @(
        $env:SystemDrive,
        $env:windir,
        $env:USERPROFILE,
        $env:LOCALAPPDATA,
        $env:APPDATA,
        $env:ProgramData,
        $env:ProgramFiles,
        ${env:ProgramFiles(x86)}
    ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | ForEach-Object {
        [System.IO.Path]::GetFullPath($_).TrimEnd('\')
    }

    foreach ($dangerousPath in $dangerousExactPaths) {
        if ($fullPath -ieq $dangerousPath) {
            return $false
        }
    }

    return $true
}

function Get-PathStats {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [switch]$ContentsOnly
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return (New-Stats)
    }

    $bytes = 0L
    $files = 0L

    try {
        $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
        if (-not $item.PSIsContainer) {
            return (New-Stats -Bytes $item.Length -Files 1)
        }

        $items = Get-ChildItem -LiteralPath $Path -Force -Recurse -File -ErrorAction SilentlyContinue
        foreach ($child in $items) {
            $bytes += [long]$child.Length
            $files++
        }
    }
    catch {
        Add-Warning "Nao consegui medir '$Path': $($_.Exception.Message)"
    }

    return (New-Stats -Bytes $bytes -Files $files)
}

function Confirm-TrinityAction {
    param([string]$Message)

    if ($Yes -or $DryRun) {
        return $true
    }

    $answer = Read-Host "$Message [s/N]"
    return @('s', 'sim', 'y', 'yes') -contains $answer.Trim().ToLowerInvariant()
}

function Invoke-CleanupPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$Label,

        [switch]$RequiresAdmin
    )

    if ($RequiresAdmin -and -not $script:IsAdmin) {
        Add-Skipped "$Label pulado: rode o terminal como Administrador para limpar esta area."
        return
    }

    if (-not (Test-Path -LiteralPath $Path)) {
        Write-Status -Level Info -Message "${Label}: nada encontrado."
        return
    }

    if (-not (Test-SafeCleanupPath -Path $Path)) {
        Add-Warning "$Label pulado: caminho considerado perigoso ou amplo demais ('$Path')."
        return
    }

    $before = Get-PathStats -Path $Path -ContentsOnly

    if ($before.Files -eq 0 -and $before.Bytes -eq 0) {
        Write-Status -Level Info -Message "${Label}: ja esta limpo."
        return
    }

    if ($DryRun) {
        Add-Summary -PotentialBytes $before.Bytes -PotentialFiles $before.Files
        Write-Status -Level Action -Message "[SIMULACAO] $Label liberaria $(Format-Bytes $before.Bytes) em $($before.Files) arquivo(s)."
        return
    }

    if (-not (Confirm-TrinityAction "Limpar $Label agora?")) {
        Add-Skipped "$Label pulado pelo usuario."
        return
    }

    Write-Status -Level Action -Message "Limpando $Label..."

    try {
        Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop
            }
            catch {
                Add-Warning "Nao removi '$($_.FullName)': $($_.Exception.Message)"
            }
        }
    }
    catch {
        Add-Warning "Falha ao limpar ${Label}: $($_.Exception.Message)"
    }

    $after = Get-PathStats -Path $Path -ContentsOnly
    $freedBytes = [Math]::Max(0L, $before.Bytes - $after.Bytes)
    $removedFiles = [Math]::Max(0L, $before.Files - $after.Files)

    Add-Summary -PotentialBytes $before.Bytes -FreedBytes $freedBytes -PotentialFiles $before.Files -RemovedFiles $removedFiles
    Write-Status -Level Success -Message "${Label}: liberado $(Format-Bytes $freedBytes) em $removedFiles arquivo(s)."
}

function Invoke-CleanupFilePattern {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory,

        [Parameter(Mandatory = $true)]
        [string]$Filter,

        [Parameter(Mandatory = $true)]
        [string]$Label
    )

    if (-not (Test-Path -LiteralPath $Directory)) {
        Write-Status -Level Info -Message "${Label}: nada encontrado."
        return
    }

    if (-not (Test-SafeCleanupPath -Path $Directory)) {
        Add-Warning "$Label pulado: diretorio considerado perigoso ('$Directory')."
        return
    }

    $files = @(Get-ChildItem -LiteralPath $Directory -Filter $Filter -Force -File -ErrorAction SilentlyContinue)
    if ($files.Count -eq 0) {
        Write-Status -Level Info -Message "${Label}: nada encontrado."
        return
    }

    $bytes = 0L
    foreach ($file in $files) {
        $bytes += [long]$file.Length
    }

    if ($DryRun) {
        Add-Summary -PotentialBytes $bytes -PotentialFiles $files.Count
        Write-Status -Level Action -Message "[SIMULACAO] $Label liberaria $(Format-Bytes $bytes) em $($files.Count) arquivo(s)."
        return
    }

    if (-not (Confirm-TrinityAction "Limpar $Label agora?")) {
        Add-Skipped "$Label pulado pelo usuario."
        return
    }

    $removedFiles = 0L
    $freedBytes = 0L

    foreach ($file in $files) {
        try {
            $size = [long]$file.Length
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
            $removedFiles++
            $freedBytes += $size
        }
        catch {
            Add-Warning "Nao removi '$($file.FullName)': $($_.Exception.Message)"
        }
    }

    Add-Summary -PotentialBytes $bytes -FreedBytes $freedBytes -PotentialFiles $files.Count -RemovedFiles $removedFiles
    Write-Status -Level Success -Message "${Label}: liberado $(Format-Bytes $freedBytes) em $removedFiles arquivo(s)."
}

function Invoke-QuickCleanup {
    Write-Status -Level Action -Message 'Iniciando limpeza rapida.'

    $paths = @(
        $env:TEMP,
        $env:TMP,
        (Join-Path $env:LOCALAPPDATA 'Temp')
    ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique

    foreach ($path in $paths) {
        Invoke-CleanupPath -Path $path -Label "Arquivos temporarios do usuario ($path)"
    }
}

function Invoke-DeepCleanup {
    Write-Status -Level Action -Message 'Iniciando limpeza profunda.'

    Invoke-QuickCleanup

    Invoke-CleanupPath -Path (Join-Path $env:windir 'Temp') -Label 'Temporarios do Windows' -RequiresAdmin
    Invoke-CleanupPath -Path (Join-Path $env:LOCALAPPDATA 'D3DSCache') -Label 'Cache de shaders DirectX'
    Invoke-CleanupPath -Path (Join-Path $env:LOCALAPPDATA 'CrashDumps') -Label 'Dumps de falha de apps'
    Invoke-CleanupPath -Path (Join-Path $env:ProgramData 'Microsoft\Windows\DeliveryOptimization\Cache') -Label 'Cache de Delivery Optimization' -RequiresAdmin
    Invoke-WindowsUpdateCacheCleanup
    Invoke-CleanupFilePattern -Directory (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer') -Filter 'thumbcache_*.db' -Label 'Cache de miniaturas do Explorer'
}

function Invoke-WindowsUpdateCacheCleanup {
    $target = Join-Path $env:windir 'SoftwareDistribution\Download'

    if (-not $script:IsAdmin) {
        Add-Skipped 'Cache do Windows Update pulado: rode como Administrador para limpar esta area.'
        return
    }

    if ($DryRun) {
        Invoke-CleanupPath -Path $target -Label 'Downloads antigos do Windows Update' -RequiresAdmin
        return
    }

    if (-not (Confirm-TrinityAction 'Parar temporariamente servicos do Windows Update e limpar downloads antigos?')) {
        Add-Skipped 'Cache do Windows Update pulado pelo usuario.'
        return
    }

    $services = @('bits', 'wuauserv')
    $runningServices = @()

    foreach ($serviceName in $services) {
        try {
            $service = Get-Service -Name $serviceName -ErrorAction Stop
            if ($service.Status -eq 'Running') {
                Write-Status -Level Action -Message "Parando servico $serviceName..."
                Stop-Service -Name $serviceName -ErrorAction Stop
                $runningServices += $serviceName
            }
        }
        catch {
            Add-Warning "Nao consegui parar ${serviceName}: $($_.Exception.Message)"
        }
    }

    try {
        Invoke-CleanupPath -Path $target -Label 'Downloads antigos do Windows Update' -RequiresAdmin
    }
    finally {
        foreach ($serviceName in $runningServices) {
            try {
                Write-Status -Level Action -Message "Reiniciando servico $serviceName..."
                Start-Service -Name $serviceName -ErrorAction Stop
            }
            catch {
                Add-Warning "Nao consegui reiniciar $serviceName. Reinicie o Windows se notar updates travados."
            }
        }
    }
}

function Get-BrowserCacheTargets {
    $targets = @()

    $chromiumBrowsers = @(
        [pscustomobject]@{ Name = 'Microsoft Edge'; Process = 'msedge'; Base = (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data') },
        [pscustomobject]@{ Name = 'Google Chrome'; Process = 'chrome'; Base = (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data') },
        [pscustomobject]@{ Name = 'Brave'; Process = 'brave'; Base = (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data') }
    )

    foreach ($browser in $chromiumBrowsers) {
        if (-not (Test-Path -LiteralPath $browser.Base)) {
            continue
        }

        $profiles = @(Get-ChildItem -LiteralPath $browser.Base -Directory -Force -ErrorAction SilentlyContinue)
        $cacheDefinitions = @(
            [pscustomobject]@{ Name = 'HTTP cache'; Path = 'Cache' },
            [pscustomobject]@{ Name = 'Code cache'; Path = 'Code Cache' },
            [pscustomobject]@{ Name = 'GPU cache'; Path = 'GPUCache' },
            [pscustomobject]@{ Name = 'Shader cache'; Path = 'ShaderCache' },
            [pscustomobject]@{ Name = 'Graphics shader cache'; Path = 'GrShaderCache' },
            [pscustomobject]@{ Name = 'Service Worker cache'; Path = 'Service Worker\CacheStorage' }
        )

        foreach ($profile in $profiles) {
            foreach ($cacheDefinition in $cacheDefinitions) {
                $cachePath = Join-Path $profile.FullName $cacheDefinition.Path
                if (Test-Path -LiteralPath $cachePath) {
                    $targets += [pscustomobject]@{
                        Browser = $browser.Name
                        Process = $browser.Process
                        Label   = "$($browser.Name) $($cacheDefinition.Name) ($($profile.Name))"
                        Path    = $cachePath
                    }
                }
            }
        }
    }

    $firefoxBases = @(
        (Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles'),
        (Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles')
    )

    foreach ($base in $firefoxBases) {
        if (-not (Test-Path -LiteralPath $base)) {
            continue
        }

        $profiles = @(Get-ChildItem -LiteralPath $base -Directory -Force -ErrorAction SilentlyContinue)
        $cacheDefinitions = @(
            [pscustomobject]@{ Name = 'HTTP cache'; Path = 'cache2' },
            [pscustomobject]@{ Name = 'startup cache'; Path = 'startupCache' }
        )

        foreach ($profile in $profiles) {
            foreach ($cacheDefinition in $cacheDefinitions) {
                $cachePath = Join-Path $profile.FullName $cacheDefinition.Path
                if (Test-Path -LiteralPath $cachePath) {
                    $targets += [pscustomobject]@{
                        Browser = 'Mozilla Firefox'
                        Process = 'firefox'
                        Label   = "Mozilla Firefox $($cacheDefinition.Name) ($($profile.Name))"
                        Path    = $cachePath
                    }
                }
            }
        }
    }

    return $targets
}

function Invoke-BrowserCleanup {
    Write-Status -Level Action -Message 'Iniciando limpeza de navegadores.'

    $targets = @(Get-BrowserCacheTargets)
    if ($targets.Count -eq 0) {
        Write-Status -Level Info -Message 'Nenhum cache de navegador conhecido foi encontrado.'
        return
    }

    $runningProcesses = @(Get-Process -Name 'msedge', 'chrome', 'firefox', 'brave' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty ProcessName -Unique)

    foreach ($target in $targets) {
        if ($runningProcesses -contains $target.Process) {
            Add-Skipped "$($target.Label) pulado: feche o navegador antes de limpar esse cache."
            continue
        }

        Invoke-CleanupPath -Path $target.Path -Label $target.Label
    }
}

function Get-RecycleBinStats {
    try {
        $shell = New-Object -ComObject Shell.Application
        $bin = $shell.Namespace(0xA)
        $items = @($bin.Items())
        $bytes = 0L

        foreach ($item in $items) {
            $size = $item.ExtendedProperty('Size')
            if ($null -ne $size) {
                $bytes += [long]$size
            }
        }

        return (New-Stats -Bytes $bytes -Files $items.Count)
    }
    catch {
        Add-Warning "Nao consegui medir a Lixeira: $($_.Exception.Message)"
        return (New-Stats)
    }
}

function Invoke-RecycleBinCleanup {
    Write-Status -Level Action -Message 'Verificando Lixeira.'
    $before = Get-RecycleBinStats

    if ($before.Files -eq 0) {
        Write-Status -Level Info -Message 'Lixeira ja esta vazia.'
        return
    }

    if ($DryRun) {
        Add-Summary -PotentialBytes $before.Bytes -PotentialFiles $before.Files
        Write-Status -Level Action -Message "[SIMULACAO] Lixeira liberaria cerca de $(Format-Bytes $before.Bytes) em $($before.Files) item(ns)."
        return
    }

    if (-not (Confirm-TrinityAction 'Esvaziar a Lixeira agora?')) {
        Add-Skipped 'Lixeira pulada pelo usuario.'
        return
    }

    try {
        Clear-RecycleBin -Force -ErrorAction Stop
        Add-Summary -PotentialBytes $before.Bytes -FreedBytes $before.Bytes -PotentialFiles $before.Files -RemovedFiles $before.Files
        Write-Status -Level Success -Message "Lixeira esvaziada: liberado cerca de $(Format-Bytes $before.Bytes)."
    }
    catch {
        Add-Warning "Nao consegui esvaziar a Lixeira: $($_.Exception.Message)"
    }
}

function Invoke-NetworkCleanup {
    Write-Status -Level Action -Message 'Limpando cache DNS.'

    if ($DryRun) {
        Write-Status -Level Action -Message '[SIMULACAO] O comando ipconfig /flushdns seria executado.'
        return
    }

    if (-not (Confirm-TrinityAction 'Executar ipconfig /flushdns agora?')) {
        Add-Skipped 'Limpeza DNS pulada pelo usuario.'
        return
    }

    try {
        $output = & ipconfig /flushdns 2>&1
        foreach ($line in $output) {
            Write-Status -Level Info -Message $line
        }
        Write-Status -Level Success -Message 'Cache DNS limpo.'
    }
    catch {
        Add-Warning "Falha ao limpar DNS: $($_.Exception.Message)"
    }
}

function Show-Banner {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host "  $script:AppName v$script:Version" -ForegroundColor Cyan
    Write-Host '  Limpeza segura para Windows via Prompt/PowerShell' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ''
    Write-Host "Admin: $(if ($script:IsAdmin) { 'Sim' } else { 'Nao' })"
    Write-Host "Log:   $script:LogFile"
    Write-Host ''
}

function Show-Usage {
    Show-Banner
    Write-Host 'Uso:'
    Write-Host '  trinity-cleaner.cmd'
    Write-Host '  trinity-cleaner.cmd Analyze'
    Write-Host '  trinity-cleaner.cmd Quick -DryRun'
    Write-Host '  trinity-cleaner.cmd Deep -Yes'
    Write-Host '  trinity-cleaner.cmd Browsers -Yes'
    Write-Host ''
    Write-Host 'Modos:'
    Write-Host '  Interactive  Menu interativo'
    Write-Host '  Analyze      Simula uma limpeza completa e mostra potencial'
    Write-Host '  Quick        Temporarios do usuario'
    Write-Host '  Deep         Quick + caches do Windows e Explorer'
    Write-Host '  Browsers     Caches de Edge, Chrome, Brave e Firefox'
    Write-Host '  RecycleBin   Esvazia a Lixeira'
    Write-Host '  Network      Limpa cache DNS'
    Write-Host ''
    Write-Host 'Flags:'
    Write-Host '  -DryRun      Simula sem remover nada'
    Write-Host '  -Yes         Nao pergunta confirmacao'
    Write-Host '  -NoColor     Saida sem cores'
    Write-Host '  -LogPath     Define arquivo de log'
}

function Show-InteractiveMenu {
    do {
        Show-Banner
        Write-Host 'Escolha sua missao:'
        Write-Host '  1. Analisar apenas (seguro, nao apaga nada)'
        Write-Host '  2. Limpeza rapida'
        Write-Host '  3. Limpeza profunda'
        Write-Host '  4. Limpar caches de navegadores'
        Write-Host '  5. Esvaziar Lixeira'
        Write-Host '  6. Limpar cache DNS'
        Write-Host '  7. Sair'
        Write-Host ''

        $choice = Read-Host 'Digite uma opcao'
        switch ($choice) {
            '1' {
                Reset-Summary
                $previousDryRun = $DryRun
                $script:DryRun = $true
                try {
                    Invoke-DeepCleanup
                    Invoke-BrowserCleanup
                    Invoke-RecycleBinCleanup
                    Show-Summary
                }
                finally {
                    $script:DryRun = $previousDryRun
                }
                Pause
            }
            '2' {
                Reset-Summary
                Invoke-QuickCleanup
                Show-Summary
                Pause
            }
            '3' {
                Reset-Summary
                Invoke-DeepCleanup
                Show-Summary
                Pause
            }
            '4' {
                Reset-Summary
                Invoke-BrowserCleanup
                Show-Summary
                Pause
            }
            '5' {
                Reset-Summary
                Invoke-RecycleBinCleanup
                Show-Summary
                Pause
            }
            '6' {
                Reset-Summary
                Invoke-NetworkCleanup
                Show-Summary
                Pause
            }
            '7' { return }
            default {
                Write-Host 'Opcao invalida. Tente de novo, jovem padawan.' -ForegroundColor Yellow
                Start-Sleep -Seconds 1
            }
        }
    } while ($true)
}

function Show-Summary {
    Write-Host ''
    Write-Host 'Resumo da execucao' -ForegroundColor Cyan
    Write-Host '------------------' -ForegroundColor Cyan

    if ($DryRun) {
        Write-Host "Potencial de limpeza: $(Format-Bytes $script:Summary.BytesPotential) em $($script:Summary.FilesPotential) arquivo(s)."
    }
    else {
        Write-Host "Espaco liberado:      $(Format-Bytes $script:Summary.BytesFreed) em $($script:Summary.FilesRemoved) arquivo(s)."
        Write-Host "Potencial analisado:  $(Format-Bytes $script:Summary.BytesPotential) em $($script:Summary.FilesPotential) arquivo(s)."
    }

    Write-Host "Avisos:              $($script:Summary.Warnings)"
    Write-Host "Itens pulados:       $($script:Summary.Skipped)"
    Write-Host "Log:                 $script:LogFile"
    Write-Host ''
}

function Invoke-SelectedMode {
    switch ($Mode) {
        'Help' {
            Show-Usage
        }
        'Interactive' {
            Show-InteractiveMenu
        }
        'Analyze' {
            $script:DryRun = $true
            Show-Banner
            Invoke-DeepCleanup
            Invoke-BrowserCleanup
            Invoke-RecycleBinCleanup
            Show-Summary
        }
        'Quick' {
            Show-Banner
            Invoke-QuickCleanup
            Show-Summary
        }
        'Deep' {
            Show-Banner
            Invoke-DeepCleanup
            Show-Summary
        }
        'Browsers' {
            Show-Banner
            Invoke-BrowserCleanup
            Show-Summary
        }
        'RecycleBin' {
            Show-Banner
            Invoke-RecycleBinCleanup
            Show-Summary
        }
        'Network' {
            Show-Banner
            Invoke-NetworkCleanup
            Show-Summary
        }
    }
}

Initialize-TrinityCleaner
if ($Mode -eq 'Analyze') {
    $script:DryRun = $true
}
Write-Status -Level Info -Message "$script:AppName v$script:Version iniciado. Modo: $Mode. DryRun: $DryRun. Admin: $script:IsAdmin."
Invoke-SelectedMode
