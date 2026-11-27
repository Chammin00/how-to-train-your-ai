<#
.SYNOPSIS
    Audits and optionally initializes the local Songe idle-compute LoRA training proxy for Ollama and local agents.

.DESCRIPTION
    Bridges the 'How to train your AI' workspace with the uv-installed Songe CLI and staged repository at
    'Popular Github Projects\agent-tools\songe\repo'. Reports installed CLI, Ollama, and GPU readiness without
    mutating configuration unless -RunInit is passed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory = $false, ValueFromPipeline = $true, ValueFromPipelineByPropertyName = $true)]
    [string]$DataDir,

    [Parameter(Mandatory = $false)]
    [switch]$RunInit
)

begin {
    $ErrorActionPreference = 'Stop'
    $ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    if (-not $ScriptDir) { $ScriptDir = $PSScriptRoot }
    Set-Location -Path $ScriptDir

    $SongeRepoDir = "g:\My Drive\Antigravity\Projects\Popular Github Projects\agent-tools\songe\repo"
}

process {
    try {
        $songeCmd = Get-Command -Name 'songe' -ErrorAction SilentlyContinue
        if ($null -eq $songeCmd) {
            throw [System.IO.FileNotFoundException]::new("Songe CLI not found on PATH. Install via: uv tool install --python 3.12 songe")
        }

        $ollamaCmd = Get-Command -Name 'ollama' -ErrorAction SilentlyContinue
        $gpuList = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue |
            ForEach-Object { $_.Name })
        $discreteGpu = @($gpuList | Where-Object { $_ -match 'NVIDIA|AMD|Radeon' })
        $gpuSummary = if ($discreteGpu.Count -gt 0) { $discreteGpu -join '; ' } elseif ($gpuList.Count -gt 0) { $gpuList -join '; ' } else { 'None detected' }

        $initExecuted = $false
        if ($RunInit) {
            if ($PSCmdlet.ShouldProcess($songeCmd.Source, "Run interactive 'songe init' to connect local model servers and agents")) {
                if (-not [string]::IsNullOrWhiteSpace($DataDir)) {
                    & $songeCmd.Source --data-dir $DataDir init
                } else {
                    & $songeCmd.Source init
                }
                $initExecuted = $true
            }
        }

        [PSCustomObject]@{
            ToolName        = 'Songe'
            CliPath         = $songeCmd.Source
            RepoPath        = if (Test-Path -LiteralPath $SongeRepoDir) { $SongeRepoDir } else { 'Not staged' }
            OllamaInstalled = ($null -ne $ollamaCmd)
            GpuDetected     = $gpuSummary
            DataDirOverride = if (-not [string]::IsNullOrWhiteSpace($DataDir)) { $DataDir } else { 'Default' }
            InitExecuted    = $initExecuted
        }
    } catch [System.IO.FileNotFoundException] {
        Write-Error -Message $_.Exception.Message -ErrorAction Stop
    } catch {
        Write-Error -Message ("Songe trainer error: {0}" -f $_.Exception.Message) -ErrorAction Stop
    } finally {
        Set-Location -Path $ScriptDir
    }
}

end {}
