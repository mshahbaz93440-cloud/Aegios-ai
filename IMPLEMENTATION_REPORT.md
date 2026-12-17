# AegisSOC V2 — Implementation & Verification Report

## Implemented

- Preserved the existing FastAPI, SQLite, Next.js, React, and TypeScript architecture.
- Added a separate read-only Windows endpoint agent.
- Added actual process-start and network-connection metadata collection using `psutil`; first process/network scan establishes a baseline to avoid flooding the SOC with every process and connection already open when the agent starts.
- Added optional Windows Security, System, Defender Operational, and Sysmon Event Log metadata collection using PowerShell `Get-WinEvent` on Windows. Only selected fields are sent; full event messages/XML are not uploaded. Command-line collection is disabled by default.
- Added optional selected-folder metadata monitoring, disabled by default. File contents are never uploaded.
- Added per-agent bearer tokens, enrollment, heartbeat, event batching, bounded offline buffering, retries, deduplication, and local endpoint inventory.
- Added local evidence-based endpoint detections, alert creation, a five-event Windows failed-logon burst rule, and an endpoint event feed.
- Added operator password authentication with scrypt hashes, short-lived sessions, and a simple local login throttle.
- Replaced the optional third-party SSE dependency with FastAPI's built-in `StreamingResponse`.
- Restricted CORS and kept the backend bound to loopback by default.
- Improved event correlation, public-IP IOC extraction, MITRE mapping, and unknown-technique handling.
- Removed made-up metric defaults. MTTD is calculated only from available source event timestamps; synthetic/manual alerts with no trustworthy timestamp are excluded from that average.
- Added opt-in Gemini enrichment. It is off by default and only sends aggregated alert counts, severity labels, and MITRE metadata; hostnames, usernames, IP addresses, paths, command lines, IOCs, and raw event bodies are not included.
- Reworked SOAR so approval records analyst intent only. Without a real response adapter, actions are marked unsupported and are not reported as executed. Asset “isolation” is not represented as real network isolation.
- Added an application-level SHA-256 audit hash chain with verification.
- Clearly distinguished seeded/simulated demo alerts from live endpoint alerts in the dashboard.
- Added Windows setup/start/stop/check scripts and setup documentation.

## Verification performed

| Check | Result |
|---|---:|
| Python `compileall` for backend and agent | Passed |
| Backend automated tests | 12 passed |
| Endpoint-agent automated tests | 7 passed |
| API integration: operator login | Passed |
| API integration: agent enrollment | Passed |
| API integration: authenticated heartbeat | Passed |
| API integration: process event -> detection -> alert | Passed |
| API integration: endpoint inventory, detail route, and event feed | Passed |
| API integration: live endpoint KPI | Passed |
| API integration: external-AI consent defaults off | Passed |
| API integration: audit hash-chain verification | Passed |
| Frontend TypeScript/TSX parser check | 15 files parsed, no syntax diagnostics |

## Not verified in this environment

- Full `npm ci` / `npm run build`: frontend dependencies could not be installed because the package registry/network was unavailable. A production Next.js build is therefore not claimed.
- Windows-only `Get-WinEvent` execution, channel permissions, Sysmon installation/configuration, and true Windows service/event behaviour: the code was tested with mocked fixtures where possible, but it must be validated on the target Windows 10/11 PC.
- End-to-end live telemetry on the user's actual PC: the API pipeline was verified in-process; final PC enrollment and dashboard observation are a local manual step.
- Measured detection precision/recall, trained ML, or broad behavioural analytics: these are not implemented. The local detector is a small explainable rule set.
- Real containment: no process termination, firewall block, account disablement, or network isolation adapter is implemented.

## First run on Windows 10/11

1. Extract this ZIP to a writable folder.
2. Open PowerShell in the extracted project folder.
3. Run `Set-ExecutionPolicy -Scope Process Bypass` only if PowerShell blocks local scripts.
4. Run `.\setup-aegis.ps1` and allow dependencies to install.
5. Edit `backend\.env`: set a private `AEGIS_ENROLLMENT_CODE` of at least 16 characters. Generate an operator password hash with `cd backend` then ` .\.venv\Scripts\python.exe -m app.security.password`; paste it into `AEGIS_OPERATOR_PASSWORD_HASH`. Set a random `AEGIS_SESSION_SECRET`.
6. Edit `endpoint-agent\config\agent.json` and set `pairing_code` to the exact same enrollment code.
7. Run `.\start-aegis-soc.ps1` from the project root.
8. Open `http://localhost:3000`, sign in, and select **Live Endpoints**. The agent should enrol and then report heartbeats. The first process/network scan is a baseline; new events appear after that scan.
9. Run the backend and agent tests using the commands in `README.md` after setup.
10. Stop with `.\stop-aegis-soc.ps1`.

Protect `backend\.env` and `endpoint-agent\config\agent.json`. The latter contains the per-agent bearer token after enrollment. Keep the backend on loopback; do not expose this development platform to the public internet.
