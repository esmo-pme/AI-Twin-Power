<#
.SYNOPSIS
    `ghost` for Windows sessions whose Ghost Bus runs inside WSL on the same machine (no SSH, no Windows Python).

.DESCRIPTION
    Runs bin/ghost of this repository inside a WSL distribution, so PowerShell sessions (GitHub Copilot CLI,
    Claude Code, a human) use the same bus files as Linux sessions in that distribution. See docs/WSL-BUS.md.

        ghost send test-claude test-cop message "hello"
        ghost wait test-cop

    Settings (environment variables of the calling session):
        GHOST_WSL_DISTRO   WSL distribution (default: Ubuntu)
        GHOST_WSL_DIR      bus folder inside WSL (default: ~/.ghost-bus; ~ is the WSL home, keep it on the
                           Linux file system, never under /mnt/c)
    Passed through when set: GHOST_PROJECT, GHOST_HUMAN, GHOST_POLL, GHOST_SETTLE, GHOST_AGENT_PID.
#>
$distro = if ($env:GHOST_WSL_DISTRO) { $env:GHOST_WSL_DISTRO } else { 'Ubuntu' }
$bus = if ($env:GHOST_WSL_DIR) { $env:GHOST_WSL_DIR } else { '~/.ghost-bus' }
$ghost = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\bin\ghost'))

$envs = @("GHOST_DIR=$bus")
foreach ($name in 'GHOST_PROJECT', 'GHOST_HUMAN', 'GHOST_POLL', 'GHOST_SETTLE', 'GHOST_AGENT_PID') {
    $v = [Environment]::GetEnvironmentVariable($name)
    if ($v) { $envs += "$name=$v" }
}
# Inside WSL: translate the Windows path of bin/ghost and run it with the arguments untouched (no shell parsing).
$run = 'g=$(wslpath -u "$1") && shift && exec python3 "$g" "$@"'

$oldEnc = $null
try { $oldEnc = [Console]::OutputEncoding; [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false) } catch { }
try {
    & wsl.exe -d $distro --exec env @envs sh -c $run ghost $ghost @args
    $rc = $LASTEXITCODE
} finally {
    if ($oldEnc) { try { [Console]::OutputEncoding = $oldEnc } catch { } }
}
exit $rc
