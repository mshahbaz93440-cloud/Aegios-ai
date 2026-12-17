# AegisSOC V2 — Live Endpoint SOC Platform

AegisSOC is a local SOC demonstration platform built with FastAPI, SQLite, Next.js, React, and TypeScript. V2 adds a separate read-only Windows endpoint agent that sends real process-start metadata, network connection metadata, and selected Windows Event Log metadata to the local backend. The dashboard has a dedicated **Live Endpoints** tab.

## Important truth-in-labeling notes

- The endpoint agent is real telemetry collection, but it is a lightweight educational agent, not a commercial EDR or antivirus product.
- Initial endpoint monitoring is read-only. No process termination, firewall modification, account disabling, or network isolation is implemented.
- SOAR actions are recommendations. Approving a recommendation records analyst intent and changes it to `unsupported` because no real response adapter is configured.
- Legacy demo playbook rows from previous versions are reclassified as `simulated`; old local “isolated” flags are reset because they were not evidence of actual network isolation.
- Startup-seeded enterprise assets and alerts are demonstration records; demo alerts are visibly prefixed `SIMULATED DEMO`. They are not real connected endpoints. Real enrolled devices appear only in **Live Endpoints**, and live alerts are tagged `LIVE`.
- Attack simulation is disabled by default and is separate from endpoint telemetry.
- The application includes a local single-operator login with scrypt password hashing and short-lived signed sessions, plus separate endpoint-agent tokens. It is not a multi-user identity system; keep the backend bound to loopback and do not expose it to the internet.

## Architecture

- **Backend:** FastAPI, SQLite, Pydantic, built-in StreamingResponse for Server-Sent Events.
- **Frontend:** Next.js 15, React 19, TypeScript, Tailwind CSS 4.
- **Endpoint agent:** Python, psutil, httpx, Windows PowerShell `Get-WinEvent` metadata collector.
- **Local addresses:** Dashboard `http://localhost:3000`, API `http://127.0.0.1:8000`, API docs `http://127.0.0.1:8000/docs`.

## Quick setup on Windows 10/11

1. Extract the project ZIP to a normal writable folder.
2. Open PowerShell in the project root.
3. Run `Set-ExecutionPolicy -Scope Process Bypass` only for the current PowerShell session if your machine blocks local scripts.
4. Run `.\setup-aegis.ps1`. This creates Python virtual environments, installs backend and agent packages, installs frontend packages, and copies local configuration examples.
5. Open `backend\.env` and set `AEGIS_ENROLLMENT_CODE` to a long private random value.
6. Generate an operator password hash: `cd backend` then run `.\.venv\Scripts\python.exe -m app.security.password`; paste the printed value into `AEGIS_OPERATOR_PASSWORD_HASH` in `backend\.env`.
7. Set `AEGIS_SESSION_SECRET` to a random secret (generate one with `python -c "import secrets; print(secrets.token_urlsafe(48))"`).
8. Open `endpoint-agent\config\agent.json` and set `pairing_code` to the exact same enrollment code. Keep this file private; it contains the agent's bearer token after enrollment.
9. Start the platform with `.\start-aegis-soc.ps1`. It starts backend, frontend, and the endpoint agent.
10. Open `http://localhost:3000`, sign in using the operator password, then select **Live Endpoints**. The PC should appear after enrollment and its heartbeat is received.
11. Stop services using `.\stop-aegis-soc.ps1`.

To re-enroll an agent after its token is revoked or lost, stop the agent, remove `agent_id` and `token` from `endpoint-agent\config\agent.json`, keep the correct `pairing_code`, and start the agent again.

## Run components separately

The dashboard API requires a signed local operator session. Generate the scrypt password hash before starting the backend; without `AEGIS_OPERATOR_PASSWORD_HASH`, the login endpoint intentionally refuses access.

### Backend

```powershell
cd backend
.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

### Frontend

```powershell
cd frontend
npm run dev
```

### Endpoint agent

```powershell
cd endpoint-agent
.\.venv\Scripts\python.exe -m aegis_agent.main
```

## What the Windows agent collects

### Process metadata

Uses `psutil` to detect processes created after the initial baseline and records PID, PPID, process name, parent process name, executable path, username where available, and creation time. SHA-256 hashing is attempted for newly observed executable files up to 64 MB; inaccessible or larger files are skipped. Command-line collection is **disabled by default** because command-line arguments can contain secrets. Enable `collect_command_line` only when needed and with awareness of the privacy impact.

### Network metadata

Uses `psutil.net_connections(kind='inet')` to notice newly observed connections and report local/remote IP, local/remote port, protocol, connection state, PID, and process name. It does not intercept or inspect packet payloads. Windows may restrict PID visibility for some connections; elevated permissions may improve coverage but are not automatically requested.

### Windows Event Log metadata

Uses PowerShell `Get-WinEvent` to read recent metadata from Security, System, Microsoft Defender Operational, and optional Sysmon Operational logs. The agent sends the channel, event ID, record ID, provider, timestamp, and a small allowlist of event fields (such as the failed-logon username/source IP or service name); it deliberately does not upload full event message bodies. Event-record bookmarks are persisted locally. The Security IDs currently queried include 4688, 4624, 4625, and 1102. Windows Defender configuration and detection events are also collected as event metadata. The System query includes 6005, 6006, 6008, 7036, and 7045. Defender includes 1116, 1117, 5001, and 5007. Sysmon is optional and includes IDs 1, 3, 5, 7, 10, 11, 12–14, 22, and 25.

Event Log access depends on Windows configuration and account permissions. If a channel is inaccessible, the agent logs a warning and continues with other sources. Some Security channels may require membership in Event Log Readers or an elevated session. This project does not change Windows audit policies. The metadata collector does not currently extract full event 4688 command-line fields.

### Optional selected-folder metadata

File metadata collection is disabled by default. To enable it, set `collect_file_metadata` to `true` and list exact directories under `watch_paths` in `agent.json`. The monitor is non-recursive and only records selected file metadata such as path, extension, size, and modified time. File contents are never read or uploaded.

## Detection rules currently implemented

The current local evidence-based rules include Office applications spawning script-capable processes, an executable running from selected user-writable paths, opt-in PowerShell encoded-command detection, selected script-capable processes making outbound connections to public IPs, selected-folder executable/script metadata changes, Windows Security log cleared (1102), repeated logon failures (4625 burst rule), Windows service installation (7045), Defender detection/configuration events, and Sysmon process-tampering event (25). A detection is an investigation lead, not proof of malware. The rule engine does not yet provide broad behavioural analytics, a trained ML classifier, or calibrated detection accuracy.

Unmapped events are labelled `UNKNOWN` rather than being forced into an unrelated MITRE technique. The current MITRE knowledge base is a small curated subset, not the complete ATT&CK catalog. Asset risk is a heuristic alert/asset score, not a trained UEBA model.

## SOAR and audit integrity

The backend queues recommendations for review. Since no real endpoint isolation, firewall, IAM, or process response adapters are supplied, approval does not execute the action. The UI and API state this explicitly. MTTD is calculated only when a source event timestamp is supplied; synthetic/manual alerts without a trustworthy source timestamp are excluded from the average and shown as unavailable. MTTR is measured from incident creation until the analyst marks the incident resolved/contained. The audit log uses an application-level SHA-256 hash chain; this is tamper-evident but not cryptographically immutable against an administrator who can rewrite the SQLite database and recompute the chain. For stronger protection, export audit records to a separately administered append-only system.

## Privacy, security, and operating boundaries

- Backend binds to `127.0.0.1` by default; do not change this to `0.0.0.0` without adding TLS, operator authentication, and network security controls.
- Agent tokens are stored in `endpoint-agent\config\agent.json`; protect it and do not commit it to Git. The agent retries brief backend startup/network failures, but invalid or revoked tokens require deliberate re-enrollment. The local operator login is throttled after five failed attempts per minute per client address.
- Change the development enrollment code before use beyond a single isolated machine.
- External Gemini enrichment is disabled by default and requires both selecting Gemini and explicitly enabling “Allow Gemini to receive redacted security summaries” in Settings. Only aggregate alert counts, severity labels, and MITRE technique metadata are transmitted; hostnames, usernames, IPs, paths, command lines, IOCs, and raw event bodies are excluded. Local triage works without any external API key. The operator can turn external enrichment off again at any time.
- No destructive malware, ransomware, credential theft, or persistence tests should be run on a personal PC. Use synthetic test fixtures and harmless generated events.

## Tests

Backend tests require an authenticated operator session for API access. The test suite uses isolated in-process checks and can be run with:

```powershell
cd backend
.\.venv\Scripts\python.exe -m pytest tests -q
cd ..\endpoint-agent
.\.venv\Scripts\python.exe -m pytest tests -q
```

From the project root, an equivalent command after setup is:

```powershell
.\backend\.venv\Scripts\python.exe -m pytest .\backend\tests -q
```

Tests cover alert correlation, false-positive handling, safe SOAR approval semantics, agent enrollment, heartbeat, telemetry ingestion, de-duplication, failed-logon correlation, endpoint detection rules, operator authentication, and audit-chain verification. Agent collector tests cover buffering, process/network metadata, selected-folder metadata, and mocked Windows Event Log bookmarks. Windows Event Log and Sysmon collection still require a real Windows machine for final validation.


## Validation status for this source package

The source package was verified in a Linux development environment. Python compile checks passed; 12 backend tests and 7 endpoint-agent tests passed; and an in-process API integration check passed for operator login, agent enrollment, heartbeat, process-event detection, alert creation, endpoint inventory/detail/event retrieval, metrics, default external-AI consent, and audit-chain verification. All 15 frontend TypeScript/TSX files parsed without syntax diagnostics. A full Next.js production build was not run because frontend npm dependencies could not be installed in the available environment. Windows-only PowerShell Event Log/Sysmon collection and the final live run on the user's Windows PC still require validation on that actual machine.

This is a local university/demo SOC platform, not a commercial EDR, antivirus, or production multi-user SIEM. It does not include a trained ML classifier or real endpoint/firewall/IAM containment adapter.


## Optional Telegram alert notifications

Telegram notifications are disabled until both Telegram settings are configured. To enable them:

1. In Telegram, open the verified `@BotFather` account and send `/newbot`. Follow its prompts and copy the bot token. Keep this token private.
2. Open your new bot's chat and press **Start** (or send `/start`).
3. To obtain your personal chat ID, open `https://api.telegram.org/bot<YOUR_BOT_TOKEN>/getUpdates` in a browser after sending `/start` to the bot. Find `message` -> `chat` -> `id`. Do not share the URL because it contains your bot token.
4. Open `backend\\.env` and set:
   - `AEGIS_TELEGRAM_BOT_TOKEN` to the token from BotFather.
   - `AEGIS_TELEGRAM_CHAT_ID` to the numeric chat ID.
   - `AEGIS_TELEGRAM_MIN_SEVERITY=high` (default; use `medium` if you also want medium alerts).
5. Restart AegisSOC. New non-false-positive alerts at or above the configured severity will be sent to Telegram.

The notifier sends a short alert summary only. If Telegram is unavailable, alert processing continues normally. Never put the bot token in frontend code, screenshots, public repositories, or the endpoint-agent configuration. Revoke/regenerate the token with BotFather if it is exposed.
