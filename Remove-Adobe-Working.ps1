# Nome do Script: PremierePro_Fix_Optimizer.ps1
# Versão: 3.1 (Com Tentativa de Download do CC Cleaner Tool)
# Objetivo: Desativar a Aceleração de GPU Agendada por Hardware (HAGS) do Windows,
#           realizar a limpeza profunda e executar automaticamente o CC Cleaner Tool.

param(
    [switch]$Force = $false
)

# =========================================================================
# ROTINA DE AUTO-ELEVAÇÃO PARA ADMINISTRADOR (Self-Elevation)
# =========================================================================

# Verifica se o script já está rodando como Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")

if (-not $isAdmin) {
    Write-Host "Adobe Premiere Pro - Ferramenta de Otimização e Limpeza" -ForegroundColor Green
    Write-Host ("=" * 70) -ForegroundColor Yellow
    Write-Host "Este script requer privilégios de Administrador para modificar o registro e arquivos de sistema." -ForegroundColor Yellow
    
    $confirm = Read-Host "Deseja reiniciar o script como Administrador? (S/N)"
    
    if ($confirm -eq 'S' -or $confirm -eq 's') {
        # Reinicia o script usando o comando 'runAs'
        Start-Process -FilePath powershell.exe -ArgumentList "-File", "`"$($MyInvocation.MyCommand.Path)`"" -Verb RunAs
        exit # Encerra a instância atual (não-admin)
    } else {
        Write-Host "Execução cancelada pelo usuário." -ForegroundColor Red
        exit
    }
}

# =========================================================================
# O SCRIPT CONTINUA AQUI (RODANDO COMO ADMINISTRADOR)
# =========================================================================

Write-Host "Adobe Premiere Pro - Ferramenta de Otimização e Limpeza" -ForegroundColor Green
Write-Host ("=" * 70) -ForegroundColor Yellow
Write-Host "STATUS: Rodando com privilégios de Administrador." -ForegroundColor Green


# --- FUNÇÃO 1: DESATIVAR A ACELERAÇÃO DE HARDWARE DO WINDOWS (HAGS) ---
function Disable-HAGS {
    Write-Host ""
    Write-Host "Passo 1: Desativando Aceleração de GPU Agendada por Hardware (HAGS)..." -ForegroundColor Cyan
    $registryPath = "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers"
    $registryKey = "HwSchMode"
    
    try {
        if (-not (Test-Path $registryPath)) {
            New-Item -Path $registryPath -Force | Out-Null
        }
        
        Set-ItemProperty -Path $registryPath -Name $registryKey -Value 1 -Type DWord -Force
        
        Write-Host "  Sucesso: Aceleração de GPU Agendada por Hardware (HAGS) desativada." -ForegroundColor Green
        Write-Host "  Nota: A alteração só terá efeito após a reinicialização do Windows." -ForegroundColor Yellow
        
    } catch {
        Write-Host "  Erro ao desativar HAGS." -ForegroundColor Red
    }
}

# --- FUNÇÃO 2: INTERROMPER PROCESSOS E SERVIÇOS DA ADOBE ---
function Stop-AdobeServices {
    Write-Host ""
    Write-Host "Passo 2: Interrompendo processos e serviços da Adobe..." -ForegroundColor Cyan
    $adobeProcesses = @(
        'Creative Cloud', 'CCXProcess', 'CCLibrary', 'AdobeIPCBroker', 
        'Adobe Desktop Service', 'AdobeUpdateService', 'Photoshop', 
        'Illustrator', 'Premiere Pro', 'AfterFX', 'CoreSync'
    )
    $adobeServices = @(
        'AdobeUpdateService', 'Adobe Genuine Monitor Service', 
        'Adobe Genuine Software Integrity Service', 'AGSService'
    )

    $killedCount = 0
    foreach ($process in $adobeProcesses) {
        $runningProcesses = Get-Process -Name $process -ErrorAction SilentlyContinue
        if ($runningProcesses) {
            $runningProcesses | Stop-Process -Force -ErrorAction SilentlyContinue
            $killedCount++
        }
    }
    
    $stoppedCount = 0
    foreach ($service in $adobeServices) {
        $svc = Get-Service -Name $service -ErrorAction SilentlyContinue
        if ($svc -and $svc.Status -eq 'Running') {
            Stop-Service -Name $service -Force -ErrorAction SilentlyContinue
            Set-Service -Name $service -StartupType Disabled -ErrorAction SilentlyContinue
            $stoppedCount++
        }
    }
    
    Write-Host "  $killedCount processos e $stoppedCount serviços da Adobe foram interrompidos/desativados." -ForegroundColor Green
    Start-Sleep -Seconds 2
}

# --- FUNÇÃO 3: LIMPEZA PROFUNDA DE ARQUIVOS E REGISTRO ---
function Clean-AdobeFilesAndRegistry {
    Write-Host ""
    Write-Host "Passo 3: Limpeza de Arquivos de Cache e Chaves de Registro (RISCO DE DADOS)..." -ForegroundColor Cyan
    
    Write-Host "  ATENÇÃO: A limpeza DELETARÁ o caminho: $env:USERPROFILE\Creative Cloud Files" -ForegroundColor Red
    Write-Host "  Certifique-se de que todos os seus arquivos de projeto estão em backup!" -ForegroundColor Red
    
    if (-not $Force) {
        $continue = Read-Host "  Tem certeza que deseja continuar a limpeza profunda (y/N)?"
        if ($continue -ne 'y' -and $continue -ne 'Y') { return }
    }
    
    $adobePaths = @(
        "C:\Program Files\Adobe", "C:\Program Files (x86)\Adobe",
        "C:\Program Files\Common Files\Adobe", "C:\Program Files (x86)\Common Files\Adobe",
        "C:\ProgramData\Adobe", "$env:LOCALAPPDATA\Adobe", "$env:APPDATA\Adobe",
        "$env:USERPROFILE\Creative Cloud Files" 
    )

    foreach ($path in $adobePaths) {
        if (Test-Path $path) {
            Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "  [OK] Removido: $path" -ForegroundColor Green
        }
    }

    $registryPaths = @(
        "HKLM:\SOFTWARE\Adobe", "HKLM:\SOFTWARE\WOW6432Node\Adobe"
    )
    foreach ($regPath in $registryPaths) {
        if (Test-Path $regPath) {
            Remove-Item -Path $regPath -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "  [OK] Registro removido: $regPath" -ForegroundColor Green
        }
    }

    $mediaCachePath = "$env:LOCALAPPDATA\Adobe\Common\Media Cache Files"
    if (Test-Path $mediaCachePath) {
        Remove-Item -Path $mediaCachePath -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [OK] Cache de Mídia do Premiere Pro limpo." -ForegroundColor Green
    }
}

# --- FUNÇÃO 4: EXECUTAR CC CLEANER (Versão Otimizada) ---
function Run-CCCleaner {
    Write-Host ""
    Write-Host "Passo 4: Executando Adobe CC Cleaner Tool (Ferramenta Oficial)..." -ForegroundColor Cyan
    
    $downloadUrl = "https://download.adobe.com/pub/adobe/cleanup_tool/win/AdobeCreativeCloudCleanerTool.exe"
    $localDir = "$env:TEMP\AdobeCleaner"
    $localPath = "$localDir\AdobeCreativeCloudCleanerTool.exe"

    # 1. Tenta encontrar a ferramenta em locais comuns ou onde foi baixada antes.
    $existingPaths = @(
        $localPath,
        "C:\AdobeCreativeCloudCleanerTool_Win\AdobeCreativeCloudCleanerTool.exe"
    )
    
    $ccCleanerPath = $existingPaths | Where-Object { Test-Path $_ } | Select-Object -First 1

    # 2. Se a ferramenta não for encontrada, tenta baixar.
    if (-not $ccCleanerPath) {
        Write-Host "  CC Cleaner não encontrado localmente. Tentando baixar..." -ForegroundColor Yellow
        
        try {
            if (-not (Test-Path $localDir)) { New-Item -Path $localDir -Type Directory -Force | Out-Null }
            
            # Baixa o arquivo
            Invoke-WebRequest -Uri $downloadUrl -OutFile $localPath -ErrorAction Stop
            $ccCleanerPath = $localPath
            Write-Host "  Download concluído com sucesso." -ForegroundColor Green
        }
        catch {
            Write-Host "  ERRO: Falha ao baixar o CC Cleaner Tool. Conexão ou permissão bloqueada." -ForegroundColor Red
            Write-Host "  Por favor, baixe-o manualmente: $downloadUrl" -ForegroundColor Yellow
            return
        }
    }

    # 3. Executa a ferramenta
    if (Test-Path $ccCleanerPath) {
        Write-Host "  Lançando CC Cleaner. Siga as instruções para 'Creative Cloud Desktop' > 'Remove All'." -ForegroundColor Yellow
        Start-Process -FilePath $ccCleanerPath -Wait
        Write-Host "  CC Cleaner concluído." -ForegroundColor Green
    }
}


# --- EXECUÇÃO PRINCIPAL ---

Disable-HAGS
Stop-AdobeServices
Clean-AdobeFilesAndRegistry
Run-CCCleaner

Write-Host ""
Write-Host ("=" * 70) -ForegroundColor Yellow
Write-Host "Otimização e Limpeza Concluídas!" -ForegroundColor Green
Write-Host "Para que as mudanças tenham efeito (especialmente a desativação do HAGS), você DEVE reiniciar seu computador." -ForegroundColor Yellow

Write-Host ""
Write-Host "Pressione Enter para sair..."
Read-Host
