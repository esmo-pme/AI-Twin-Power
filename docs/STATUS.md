# Project Status

**Updated:** 2026-12-18

## Current State

- **Single consolidated repo:** Twin Power guide ([Twin-Power.md](../Twin-Power.md)) and Ghost Bus v2 ([GHOSTS-BUS.md](../GHOSTS-BUS.md)) are unified in `AI-Twin-Power`.
- **Ghost Bus v2 (P0–P3 implemented & tested):**
  - Bus-host CLI & SSH forced-command gateway: [bin/ghost](../bin/ghost) (Python 3.9+, stdlib only, configurable `human` / `human_actors` / `project_aliases`).
  - Worker client, zero-token command & local-LLM runners, and cross-platform setup scripts: [clients/](../clients/), [docs/JOIN.md](JOIN.md).
  - Test suite: [tests/test_ghost.py](../tests/test_ghost.py) — **55/55 tests passing** (including fake-SSH gateway round trips, lock waiter queue, safe `ghost join`, custom human actor, and mock Ollama runner).
- **Live v1 → v2 cutover (P4):** Completed on Bombus; v1 bash binary and `V1InteropTests` retired.
- **Next-stage multi-OS architecture proposals (Blind Dual Design):**
  - [ARCHITECTURE-PROPOSAL-agy.md](ARCHITECTURE-PROPOSAL-agy.md)
  - [ARCHITECTURE-PROPOSAL-claude.md](ARCHITECTURE-PROPOSAL-claude.md)
  - Both written independently; not yet challenged or merged.

- **Bus in WSL for sessions on one Windows machine** (branch `feature/multi-os-architecture`, guide [WSL-BUS.md](WSL-BUS.md)):
  - Chosen over a Windows-native bus host (needs a port of the locking/process code) and over SSH workers to a local WSL bus (needs Windows Python, sshd, keys, networking).
  - Wrappers [clients/wsl/ghost.ps1](../clients/wsl/ghost.ps1) (PowerShell / Copilot CLI) and [clients/wsl/ghost](../clients/wsl/ghost) (Git Bash / Claude Code) run `bin/ghost` inside WSL via `wsl.exe`. No bus code change, nothing installed.
  - New creator **`cop`** (GitHub Copilot CLI, any model); `ghost join` also briefs an existing `.github/copilot-instructions.md`.
  - Proven 2026-12-17 with separate `pwsh` processes as `test-claude` / `test-cop` on the test bus `~/ghost-test`: both directions plus review-request → pass. Tests **58/58** (run inside WSL Ubuntu).

## Untested / Pending

- **Live session round trip:** a real Claude Code session (`test-claude`) and a real Copilot CLI session (`test-cop`) on the WSL bus, including how Copilot keeps `ghost wait` armed (background promotion vs. blocking `--timeout`).
- **Notebook (second Windows machine):** joins later as an SSH worker of the WSL bus; needs sshd in WSL, mirrored networking or a port proxy, a firewall rule and WSL autostart, each to be approved first ([WSL-BUS.md §6](WSL-BUS.md#6-later-a-second-windows-machine-notebook)).

- **Real Windows worker test:** `clients/windows/Join-GhostBus.ps1`, `HKCU\...\Run` autostart, `pythonw` / `CREATE_NO_WINDOW`, and Git Bash shim are untested on a real Windows machine.
- **macOS onboarding:** `macos/join-ghostbus.sh`, `launchd` LaunchAgent, and `sysctl`/Metal discovery are proposed in the architecture docs, not yet implemented.

## Resume Here Next Session

0. **Live test on this machine:** reset the test bus (`wsl -d Ubuntu --exec rm -rf ~/ghost-test`, then `ghost init`), put `C:\GIT\AI-Twin-Power\clients\wsl` on PATH with `GHOST_WSL_DIR=~/ghost-test`, start Copilot CLI as `test-cop` in one PowerShell window and Claude Code as `test-claude` in another; run send/wait both ways and one review-request with a pass or fail reply. Then update [WSL-BUS.md](WSL-BUS.md) with the result and open a PR to upstream.
1. Run a **Twin Power challenge & merge** (pattern 4.1 steps 4–5 / 4.2) on [ARCHITECTURE-PROPOSAL-agy.md](ARCHITECTURE-PROPOSAL-agy.md) and [ARCHITECTURE-PROPOSAL-claude.md](ARCHITECTURE-PROPOSAL-claude.md) to produce one unified multi-OS architecture spec.
2. Prepare the bus host (`sshd` hardening per [docs/JOIN.md §1](JOIN.md#1-bus-host-one-time-preparation)) and run the first real Windows worker join test.
3. Implement the agreed next-stage milestones (macOS support, cross-instance work sharing).
