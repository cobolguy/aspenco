# Design — Hosting the Aspen extract pipeline on AWS Lightsail

**Status (2026-10-09):** Design only. Not built. Cobol Group AWS setup and F5-from-AWS validation remain unverified. Nimble specifies daily SFTP, but connection details and Munis adjustment handling must be finalized before implementation.

**Current handoff:** See `../AGENTS.md`. Jeff sent v1.5 September 28 and followed up October 6. The 60-day replay is agreed in correspondence; invoice-number-only correction detection is invalid because corrected bills retain their number. Confirm whether the extract sees adjustments before finalizing delivery. Older “delivery TBD” statements below describe the August design, not current vendor direction.
**Author:** Kent Hudson (with Claude)
**Created:** 2026-08-10
**Supersedes:** the "Option B" recurring-schedule design in [`../CLAUDE.md`](../CLAUDE.md), which routed around a constraint that no longer exists.

---

## 1. Purpose

Move the nightly Aspen utility-billing extract off Kent's Mac and onto a always-on Linux host, so the job runs unattended, on a stable IP, with real failure detection.

Today the extract is a manual sequence: bring up the Tyler F5 VPN by hand (requires typing a macOS `sudo` password at a TTY), run xtrax twice, convert line endings, package, and email. It works, but it only happens when Kent does it.

## 2. Why now

Two things changed on 2026-08-10:

1. **Aspen is leaving MyMeter for Nimble Energy.** MyMeter enforced a source-IP allowlist on its SFTP user, which forced the previous design into an awkward two-hop shape (Mac → S3 → Aspen's Windows server → SFTP) purely so the final push originated from an allowlisted address. That constraint is gone. The architecture should be re-derived, not inherited.
2. **The pipeline is starting fresh with a new vendor.** Cheapest possible moment to change where it runs.

There is also a standing lesson from this engagement worth designing against explicitly: in mid-July 2025 Aspen migrated their billing DB to the cloud, the on-prem scheduled task kept running and **kept reporting success against a database that was no longer receiving data**, and nobody noticed for ten months. Silent success is the primary failure mode of this system. See §10.

## 3. Blocking prerequisite — validate before building anything

> **Does the Tyler F5 concentrator (`2secure.tylerhost.net`) accept a connection from an AWS IP address?**

This is unverified and it invalidates the entire design if the answer is no. Tyler may filter by geography, by source range, or object to datacenter IPs on principle. Every other task in this document is routine sysadmin work; this one question is the linchpin.

**Test:** provision the smallest Lightsail instance, `apt install openconnect`, attempt a connection. ~30 minutes, negligible cost, destroy afterward. **Do this before writing any other code.**

Secondary question, same session: **does Tyler permit two concurrent sessions for `4668kenth`?** If not, the server and Kent's Mac will fight over the tunnel, and any ad-hoc work from the Mac will silently kill the nightly job (or vice versa). If concurrency is disallowed, request a second service account from Tyler for the server.

## 4. Target architecture

```mermaid
flowchart LR
    subgraph AWS["AWS Lightsail — Cobol Group account"]
        direction TB
        T["tyler-vpn.service<br/>(openconnect, always on)"]
        X["aspen-extract.timer<br/>(nightly)"]
        T -.->|Requires| X
    end
    subgraph Tyler["Tyler Cloud"]
        DB[("mun4668prod<br/>10.151.29.73")]
    end
    N["Nimble Energy<br/>(delivery method TBD)"]
    AL["Alert → Kent<br/>(SNS email)"]

    X -->|F5 tunnel| DB
    X --> N
    X -->|on failure or stale data| AL
```

Single host, no intermediate storage, no second machine. The Aspen Windows server is **out of the picture entirely** — it existed only to own the allowlisted egress IP.

| Component | Choice | Rationale |
|---|---|---|
| Host | Lightsail, 1 GB / 2 vCPU / 40 GB, Ubuntu 24.04 LTS | §5 |
| Region | `us-east-1` (or `us-west-2`, closer to Colorado) | Latency is irrelevant here; pick for consistency with existing account |
| VPN | `openconnect` as a systemd unit | §7 |
| Scheduler | systemd timer, not cron | Dependency ordering on the VPN unit; cron has no equivalent |
| Extract | xtrax from `git@rkenthudson:rkenthudson/xtrax.git` in a venv | Same tool as today, no rewrite |
| Secrets | AWS SSM Parameter Store (SecureString) | §8 |
| Delivery | **TBD — pending Nimble** | §9 |
| Alerting | SNS topic → Kent's email | §10 |

## 5. Instance sizing and cost

| Option | Monthly | Notes |
|---|---|---|
| **Lightsail 1 GB** | **$5.00** | Flat. Bundles 2 TB transfer. Free static IP while attached. ← recommended |
| Lightsail 512 MB | $3.50 | Too tight; see below |
| EC2 `t4g.nano` + 10 GB gp3 | ~$4.00 | Cheaper on paper, bills across a dozen line items, static IP is a separate Elastic IP resource |

Lightsail wins on simplicity rather than raw price — the gap is under a dollar. The **free static IP** is the substantive argument: MyMeter enforced a source-IP allowlist, that is common in this industry, and if Nimble does the same we will want a stable egress address already in hand.

**Take the 1 GB tier, not 512 MB.** The customer extract is ~17,000 rows and pyodbc materializes the result set in memory before writing. $18/year is not worth the risk of an OOM at 2am on a job whose entire purpose is running unattended.

Storage is a non-issue: both CSVs total ~7.5 MB per run; 40 GB holds years of dated archives.

## 6. Prerequisites

- [ ] AWS profile for Cobol Group configured locally (`aws configure --profile cobolgroup`). **Currently only a `default` profile exists** (`us-east-1`). This instance must **not** land in the GovUS account.
- [ ] Confirm which Cobol Group AWS account/billing entity to use.
- [ ] SSH keypair for the instance, added to `~/.ssh/config` alongside the existing lightsail/EC2 entries.
- [ ] §3 validation passed.

All CLI examples below assume `--profile cobolgroup`.

## 7. VPN without `sudo`

The current friction — "how do I script past the macOS password prompt" — **does not exist on Linux.** systemd starts units as root itself. There is no prompt to defeat and no sudoers exception needed.

`/etc/systemd/system/tyler-vpn.service`:

```ini
[Unit]
Description=Tyler F5 VPN (openconnect)
After=network-online.target
Wants=network-online.target

[Service]
Type=exec
ExecStart=/usr/sbin/openconnect --protocol=f5 --user=4668kenth \
  --passwd-on-stdin --non-inter --setuid=nobody 2secure.tylerhost.net
StandardInput=file:/etc/tyler-vpn/password
Restart=on-failure
RestartSec=30

[Install]
WantedBy=multi-user.target
```

```bash
systemctl enable --now tyler-vpn
```

Notes:

- **`StandardInput=file:` rather than a command-line password.** `--passwd-on-stdin` fed from a pipeline in a shell script leaks the password into the process list and shell history. Reading from a root-owned `0600` file avoids both.
- `--setuid=nobody` drops privileges after the tunnel is established.
- `Restart=on-failure` means a dropped tunnel self-heals, which a Mac-based cron job never did.
- Requires `/dev/net/tun`, present on a Lightsail VM. (It would *not* be available in an unprivileged container — relevant if anyone later proposes Fargate.)

## 8. Secrets

Two secrets: the F5/SQL password (currently the same value, `4668kenth`) and eventually whatever Nimble delivery requires.

**Preferred:** SSM Parameter Store `SecureString`, e.g. `/aspen/tyler/password`, fetched at boot by a `ExecStartPre` hook that writes `/etc/tyler-vpn/password` with `0600`, or fetched per-run by the extract script. Gives rotation, audit trail, and IAM control, and keeps credentials out of instance snapshots.

**Acceptable minimum:** root-owned `0600` files, provisioned once by hand. Simpler, but the credential ends up inside any snapshot of the instance.

Either way, attach a Lightsail instance role scoped to *only* the relevant SSM parameter paths. **Do not** copy `~/Desktop/creds/aspen_co.txt` to the server.

The password should be treated as rotating: Tyler has changed it before, and `cloud/sql_params.md` has drifted out of sync with reality more than once. A rotation should mean updating one SSM parameter, not editing files on a host nobody logs into.

## 9. Extract job

`/etc/systemd/system/aspen-extract.service` (oneshot) + `aspen-extract.timer`:

```ini
[Unit]
Description=Aspen nightly billing extract
Requires=tyler-vpn.service
After=tyler-vpn.service

[Service]
Type=oneshot
User=aspen
ExecStart=/opt/aspen/run_extract.sh
```

```ini
[Timer]
OnCalendar=*-*-* 02:30:00
Persistent=true
```

`Requires=` is the important line: **if the tunnel is down, the job does not run at all**, rather than running and producing an empty or stale file. `Persistent=true` catches up a run missed while the instance was stopped.

`run_extract.sh` responsibilities:

1. Verify the tunnel is actually carrying traffic — `route -n get 10.151.29.73` and confirm the interface is a `tun*`, **not** `nc -u -z 10.151.29.73 1434`. UDP has no handshake, so `nc -z` reports success even with the tunnel down; the existing check documented in CLAUDE.md is unreliable and must not be carried over.
2. Run both extracts (`-t customers`, `-t billings`).
3. Convert LF → CRLF (`perl -i -pe 's/(?<!\r)\n/\r\n/'`). xtrax on Linux writes LF, same as macOS; the recipient format has always been CRLF.
4. Validate before delivering: non-zero row count, expected field counts (**23** billing / **56** customer), and a `max(bill_date)` within an expected recency window. Fail loudly rather than shipping a bad file.
5. Deliver (§10).
6. Archive a dated copy locally; prune beyond N days.

### Required code change — sliding window

`cloud/scripts/billing_history_extract.sql` currently carries a **hand-edited static date** (`>= '2026-06-01'` as of today, `> '2025-07-10'` before that). On a schedule this re-ships the entire backlog every single night.

Convert to a rolling window before go-live:

```sql
where bh.utblh_bill_date >= dateadd(day, -60, cast(getdate() as date))
  and bsv.utbls_serv_type = 'M'
```

60 days is a starting point — wide enough to absorb a few missed runs and late-posted bills, narrow enough to keep files small. Confirm with Nimble whether they want incremental deltas or a rolling re-send they can upsert against; that decision may change the window.

The customer extract stays a full snapshot; it has no incremental key. That is also how the original on-prem job worked.

### Timezone

Set the instance to `America/Denver`. The `MMDDYYYY` filename suffix derives from the local date, and a UTC host would stamp files with tomorrow's date for any run after 5–6pm Mountain — cosmetic, but confusing when reconciling a delivery against a date.

## 10. Delivery — open

**Nimble Energy has not specified how they want data delivered.** The 2026-08-10 handoff was a one-off password-protected zip emailed to Jeff Soplop. Plausible options, cheapest first:

| Method | Fit |
|---|---|
| S3 bucket Nimble reads | Best if they'll take it — durable, IAM-controlled, audit trail, no delivery code |
| SFTP push to Nimble | Reuses `upload_to_mymeter.py` almost verbatim; **ask about source-IP allowlisting immediately** |
| API POST | Requires the most new code |
| Email attachment | Works today, worst fit for automation |

**Do not build the delivery leg until Nimble answers.** Everything upstream of it (§7–§9) is delivery-agnostic and can be built now.

Ask Jeff early whether Nimble allowlists source IPs. That single question determines whether the Lightsail static IP is a convenience or a hard requirement.

## 11. Monitoring

The failure this system must detect is **not** "the job crashed." It is "the job succeeded and the data was stale" — precisely what happened for ten months after the July 2025 migration.

Three layers:

1. **Job failure** — `OnFailure=` on the systemd unit fires a handler that publishes to SNS. Email to Kent.
2. **Data freshness (the important one)** — after each run, assert `max(bill_date)` is within an expected window of today. Aspen bills monthly at month-end, so the threshold must accommodate a normal mid-month lull; something like "no new bill dates in 45 days" is a reasonable trip. **This check is what would have caught the original incident.**
3. **Heartbeat** — a successful run publishes a CloudWatch custom metric; alarm on *absence* of the metric for >36 hours. Catches a wedged instance, a dead tunnel, or a stopped timer, none of which produce a failure signal on their own.

A success email every night is worse than useless — it trains you to ignore it. Alert only on failure, staleness, and silence.

## 12. Build sequence

| Phase | Work | Gate |
|---|---|---|
| **0** | Validate F5 from an AWS IP; check concurrent-session policy (§3) | **Hard gate — stop if this fails** |
| 1 | Cobol Group AWS profile; provision instance; static IP; SSH config | |
| 2 | Base install: `openconnect`, `msodbcsql18` + `unixodbc`, Python 3.12, git | Verify ODBC driver has an arm64 build if an ARM instance type is chosen |
| 3 | Deploy xtrax + venv; run a manual extract on the server; **byte-compare against a known-good local extract** | Output must match today's format exactly |
| 4 | `tyler-vpn.service`; reboot; confirm tunnel comes up unattended | |
| 5 | Sliding-window SQL change (§9); timer; validation logic | |
| 6 | Monitoring (§11) | |
| 7 | Delivery leg | Blocked on Nimble (§10) |
| 8 | Run in parallel with manual process for 1–2 weeks before cutover | |
| 9 | Decommission: disable the Aspen Windows scheduled tasks properly | They are currently only *disabled*, not removed |

Phases 1–6 are buildable as soon as the AWS profile exists. Phase 7 is the only one gated on a third party.

## 13. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| F5 rejects AWS source IPs | **Fatal to the design** | Phase 0 gate; fall back to a Mac launchd job or an on-prem host |
| Concurrent-session limit on `4668kenth` | Server and Mac fight over the tunnel | Request a dedicated service account from Tyler |
| Tyler rotates the SQL/VPN password | Silent nightly failure | SSM parameter + alerting on §11 layer 1 |
| Tyler changes schema during a Munis upgrade | Extract breaks or silently shifts columns | Field-count assertion in the validation step |
| Nimble requires source-IP allowlisting | Delivery leg blocked | Static IP already in place; ask Jeff now |
| Instance credentials captured in a snapshot | Credential exposure | SSM over on-disk files (§8) |
| Single host, no redundancy | A day's delivery missed | Acceptable — data is a rolling window, next run self-heals. `Persistent=true` covers restarts |

## 14. Open questions

1. Which Cobol Group AWS account, and who owns billing?
2. Region — `us-east-1` for consistency, or `us-west-2` for proximity?
3. Nimble's delivery method, and whether they allowlist source IPs. **Ask Jeff Soplop.**
4. Does Nimble want a rolling re-send (upsert) or true incremental deltas? Determines the window in §9.
5. Confirm Tyler's concurrent-session policy.
6. Is the `AspenCo_MyMeter_*` filename prefix staying, now that MyMeter is being retired? Nimble is building against the current format, so changing it is a coordination cost — but living with a competitor's name in the filename forever is odd.
7. Retention: how long to keep dated archives on the instance?

---

## Appendix — current manual procedure (what this replaces)

1. From **Terminal.app** (not from inside Claude Code — `sudo` needs a TTY):
   ```bash
   echo '<f5-password>' | sudo openconnect --protocol=f5 --user=4668kenth \
     --background --passwd-on-stdin 2secure.tylerhost.net
   ```
2. Hand-edit the static cutoff in `cloud/scripts/billing_history_extract.sql`.
3. Run xtrax twice (`-t billings`, `-t customers`) — see CLAUDE.md.
4. `perl -i -pe 's/(?<!\r)\n/\r\n/' cloud/exports/*.csv`
5. Sanity-check row counts, field counts, min/max bill date.
6. Copy to a dated folder, zip with a password, email.
7. `sudo pkill openconnect` from Terminal.

Roughly 15 minutes of attention when everything works, and it only happens when Kent remembers.
