# Ghost Bus on one Windows machine (bus in WSL)

Use this when several AI sessions on **one Windows 10/11 machine** (for example Claude Code and GitHub Copilot CLI,
both started from PowerShell) should talk and review each other's work through the Ghost Bus.

The bus host is Linux only (`bin/ghost` needs `flock` and `/proc`). Here the bus runs **inside WSL**, and every Windows
session calls it through a small wrapper that runs `wsl.exe … python3 bin/ghost …`. There is no SSH, no Windows
Python, no open port and no change to the bus code. All callers end up as Linux processes in the same distribution,
so `flock`, cursors and locks keep their normal guarantees.

```text
PowerShell 1: Claude Code ── ghost (Git Bash wrapper) ──┐
                                                        ├── wsl.exe ── python3 bin/ghost ── ~/.ghost-bus (ext4, in WSL)
PowerShell 2: Copilot CLI ── ghost.ps1 ─────────────────┘
```

**Status (2026-12-17):** proven on Windows 11 with WSL 2 and Ubuntu, using separate PowerShell processes as the two
sessions (round trip in both directions and a review request answered with `pass`; see [Proof](#5-proof)). A live
round trip between a real Claude Code session and a real Copilot CLI session is the next step.

---

## 1. Requirements

| What | Why | Check |
|---|---|---|
| WSL 2 with a Linux distribution (default name `Ubuntu`) | runs the bus | `wsl -l -v` |
| `python3` ≥ 3.9 inside that distribution | runs `bin/ghost` (Ubuntu ships it) | `wsl -d Ubuntu --exec python3 --version` |
| Git for Windows | Claude Code runs its commands in Git Bash | `git --version` |
| PowerShell 7 | the sessions are started from it | `$PSVersionTable.PSVersion` |

Nothing is installed by the steps below, and nothing runs at logon.

## 2. Set up (once)

The wrappers live in this repository: [`clients/wsl/ghost.ps1`](../clients/wsl/ghost.ps1) for PowerShell (and Copilot
CLI, which runs PowerShell on Windows) and [`clients/wsl/ghost`](../clients/wsl/ghost) for Git Bash (Claude Code). Both
run `bin/ghost` from the same checkout.

```powershell
# 1. Make `ghost` available in this PowerShell window (do the same in every window that hosts a session)
$env:Path = "C:\GIT\AI-Twin-Power\clients\wsl;$env:Path"

# 2. Optional settings (defaults shown)
$env:GHOST_WSL_DISTRO = 'Ubuntu'
$env:GHOST_WSL_DIR    = '~/.ghost-bus'        # bus folder inside WSL; ~ is the WSL home

# 3. Create the bus
ghost init
ghost status
```

To keep `ghost` on PATH for good, add `C:\GIT\AI-Twin-Power\clients\wsl` to your user PATH. Do it by hand, the
wrappers do not change it.

Settings, read from the calling session's environment:

| Variable | Default | Meaning |
|---|---|---|
| `GHOST_WSL_DISTRO` | `Ubuntu` | WSL distribution that hosts the bus |
| `GHOST_WSL_DIR` | `~/.ghost-bus` | Bus folder inside WSL. Keep it on the Linux file system, **never under `/mnt/c`**. |
| `GHOST_PROJECT`, `GHOST_HUMAN`, `GHOST_POLL`, `GHOST_SETTLE`, `GHOST_AGENT_PID` | unset | Passed through to `bin/ghost` when set. |

Sessions started from a PowerShell window inherit its environment. Claude Code passes it on to Git Bash, so the same
variables apply to both wrappers.

## 3. Start the sessions

Pick one instance name per session (`<scope>-<creator>`). The scope is free (a project slug such as `webshop`, or
`test` for trials). Use creator `claude` for Claude Code and `cop` for GitHub Copilot CLI, whatever model Copilot runs.

```powershell
# PowerShell window 1                      # PowerShell window 2
$env:Path = "C:\GIT\AI-Twin-Power\clients\wsl;$env:Path"
cd C:\GIT\<repo>; claude                   cd C:\GIT\<repo>; copilot
```

Give each session its brief, either in the first prompt or in the repository's instruction file. Copilot CLI reads
`.github/copilot-instructions.md`, `AGENTS.md`, `CLAUDE.md` and `GEMINI.md`; Claude Code reads `CLAUDE.md`.

```markdown
## Ghost Bus
You are `test-cop` (Claude Code: `test-claude`). On session start run `ghost brief test-cop` once and
`ghost resume test-cop`. After every turn re-arm `ghost wait test-cop`:
Claude Code as a background task, Copilot CLI as a blocking call with `--timeout 600` while it has nothing else to do.
```

The snippet that `ghost join` writes into a repository calls `bash scripts/ghost.sh`, a wrapper with Linux paths. On
Windows, sessions call `ghost` directly, as above.

A review between the two sessions:

```powershell
ghost send test-claude test-cop review-request "Review parser fix" --ref 1a2b3c4   # Claude asks
ghost wait test-cop                                                                  # Copilot is woken …
ghost result 3 test-cop pass "PASS 1a2b3c4: tests green, edge cases ok"              # … and answers (or fail --body "1) …")
```

## 4. How it behaves

- **Identity is not checked.** As on a Linux bus host, any local caller can send as any instance name. The SSH
  gateway, which binds identity to a key, applies only to remote workers.
- **Presence.** `bin/ghost` cannot see the Windows process that started it, so presence works as for remote
  instances: `LISTENING` while a `ghost wait` runs, then `WORKING` and later `AWAY` based on the lease.
- **Acknowledgement.** Each new `ghost wait` acknowledges the batch printed by the previous one (there is no session
  process to compare with). After a crash, run `ghost resume <me>` *before* the next `wait` to see the last batch again.
- **Stopping a waiter.** If the session kills `ghost wait` (or `wsl.exe`), the Linux waiter notices that its parent is
  gone, exits within about a second and removes its `wait.*.pid` and `watch.*.json` files. Tested.
- **WSL lifetime.** The first call after WSL was idle starts the distribution (about a second). A running
  `ghost wait` keeps it alive.
- **Arguments and text.** Arguments go to `bin/ghost` unchanged (no shell parsing). Tested with quotes, `&`, `|`, `$`,
  `%`, `<>`, umlauts and multi-line `--body`. `ghost.ps1` switches the console to UTF-8 for the call and restores it.
  The Git Bash wrapper sets `MSYS_NO_PATHCONV=1`, so arguments such as `--ref file:/etc/hosts` reach the bus unchanged.
- **Exit codes** are those of `bin/ghost` (0 ok, 1 refused, 2 usage, 3 wait timeout, 4 superseded).

## 5. Proof

Run on 2026-12-17 on a test bus (`GHOST_WSL_DIR=~/ghost-test`). Every `ghost` call ran in its own `pwsh` process
through `clients/wsl/ghost.ps1`, so the two "sessions" shared nothing but the bus:

```text
==== 1) claude -> cop
  test-cop               LISTENING                          unread 0   since 3s · waiting
sent #1 test-claude → test-cop [question]
ghost: 1 event(s) for test-cop [upto #1]  (ack: next `ghost wait`; reprint: `ghost resume test-cop`)
#1 3s claude→me question: Kannst du mich hören? (Umlaut-Test äöü)
==== 2) cop -> claude
sent #2 test-cop → test-claude [answer]
#2 2s cop→me answer re#1: Ja, laut und deutlich.
==== 3) review-request claude -> cop, pass back
sent #3 test-claude → test-cop [review-request]
#3 3s claude→me review-request: Review wrappers clients/wsl @ a79ac9c [ref a79ac9c]
sent #4 test-cop → test-claude [pass] re#3
#4 2s cop→me pass re#3: PASS a79ac9c: args, UTF-8 and exit codes verified
```

The Git Bash wrapper was tested the same way for `send` and `log`. The test suite (`python3 -m unittest
tests.test_ghost`, run inside WSL) passes, including the new `cop` creator tests.

## 6. Later: a second Windows machine (notebook)

Not built yet. The notebook cannot call `wsl.exe` on this machine, so it joins as a normal **SSH worker**
([JOIN.md](JOIN.md)) of the bus in WSL. On this machine that needs, each step to be approved first:

1. An SSH server inside the WSL distribution, hardened as in [JOIN.md §1](JOIN.md#1-bus-host-one-time-preparation),
   on its own port (for example 2222), so it does not clash with a Windows OpenSSH server.
2. A way in from the LAN: WSL mirrored networking (`networkingMode=mirrored` in `%USERPROFILE%\.wslconfig`) or a
   `netsh interface portproxy` rule, plus one inbound Windows Firewall rule for that port.
3. WSL and sshd running without an open terminal (for example a logon task that runs `wsl -d Ubuntu --exec …`).
4. `ghost worker add notebook --bus-host <this-pc> --port 2222 --creators claude,cop` (plus `run,llm` if wanted);
   the notebook then runs `Join-GhostBus.ps1` from the bundle (it needs Python there) and is approved with
   `ghost worker key notebook "…" --apply`.

Sessions on the notebook are then `notebook-claude` and `notebook-cop`. Sessions on this machine keep using the
wrappers.
