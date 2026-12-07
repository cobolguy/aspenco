# Aspen — utility billing extracts

> **2026-08-10 — direction change.** Aspen is **moving off MyMeter**. Their replacement vendor is **Nimble Energy**, who are building an integration against the same two extract files. MyMeter SFTP delivery is now historical; everything below about `services.mymeter.co`, the source-IP allowlist, and the Option B recurring-schedule design is **reference only** until Nimble specifies how they want data delivered. The file *format* is still live — Nimble is building to it.

Aspen is a utility client. Two `|`-delimited CSVs were pushed nightly to MyMeter SFTP (`services.mymeter.co`, user `FTP_Aspen`):

- `AspenCo_MyMeter_Customer_Export.csv` — full snapshot of accounts
- `AspenCo_MyMeter_Billing_History_Export.csv` — historical billing records

The extract tool is `xtrax`, a Python ETL Kent wrote (SQL → CSV/XLSX → optional SFTP). Repo: `git@rkenthudson:rkenthudson/xtrax.git`, local clone at `~/code/python3/xtrax/` with a working macOS venv (`~/code/python3/xtrax/venv/`).

## Current delivery status — December 7, 2026

- Jeff Soplop sent transfer spec v1.9 and approved the customer schema additions: Service Record ID, Meter Record Type, Service Start Date, and Service End Date. The source billing-service key and meter-record type are optional billing fields and can follow the test delivery. Jeff confirmed the unmatched billing counts and accepted the validated usage corrections and older-adjustment replay.
- Nimble's SFTP endpoint is `sftp.nimble-energy.com:22`, user `AspenBenchmarkingSFTP`, directory `/inbound`. Authentication uses an SSH key. Nimble does not require source-IP allowlisting. The live Ed25519 host fingerprint matched Jeff's email (`SHA256:X45GRH5XZzgBOUFvnq2X3l0NOuaXatxZGetOXAPWQLk`). Kent confirmed sending the dedicated public key December 7. Await key installation, then retry authentication. The private key is local and must stay out of Git.
- After authentication, upload the three December 1 review files from `cloud/exports/nimble/review_12012026/` for test ingest: full billing replay (14,513 rows), older-adjustment subset (65 rows), and customer candidate (17,177 rows). The CSVs are ignored customer data. Upload and ingest are pending.
- After Nimble confirms ingest, coordinate the one-time approximately 24-month backfill, followed by daily delivery by 5 AM Mountain. The daily files are a full customer snapshot and a 60-day billing replay plus older bills with recently posted adjustments. Production filenames are `AspenCo_Nimble_Customer_Export_MMDDYYYY.csv` and `AspenCo_Nimble_Billing_History_Export_MMDDYYYY.csv`.

See [Jeff's December 7 email and spec](https://mail.google.com/mail/u/0/#all/1a250b04bb07c560), the [December 1 validation handoff](docs/session-handoff-2026-12-01.txt), and the [Nimble query notes](cloud/scripts/nimble/README.md). The October snapshot and MyMeter procedures below are historical.

## Historical status snapshot (2026-10-09)

- **Aspen is leaving MyMeter.** Nimble Energy is the incoming vendor. This removes the SFTP source-IP allowlist as a blocker — it was the hardest constraint in the whole project and it no longer applies.
- **Nimble Energy handoff delivered 2026-08-10.** Fresh extracts run against the cloud DB, billing window `>= '2026-06-01'` (14,492 records, bill dates 06/02/2026 → 08/03/2026) and a full 17,044-account customer snapshot. Staged in `cloud/exports/nimble/` with `_08102026` suffix. Sent to **Jeff Soplop at Nimble Energy** by email as a password-protected zip (1.1 MB). Delivery is ad-hoc email, not SFTP.
- **Gap fill done (2026-05-25).** Covered bill dates 2025-07-14 → 2026-05-22, delivered via Google Drive: `Clients/Aspen/MyMeter Catch-up 2025-07 to 2026-05/` in `khudson@cobolgroup.io` Drive (folder id `1GvXU-BdY4Hgw3RNJPniqMcNHv9kJ8kM8`), `_05252026` suffix. Aspen pushed those to MyMeter themselves.
- **Recurring schedule still not built and on hold.** Nimble has specified daily SFTP, but endpoint, credentials, final filenames, and adjustment handling remain unresolved. The target hosting design is a single Cobol Group Lightsail instance; the old MyMeter two-hop Option B is historical.
- **Extract path fully validated on 2026-08-10** end to end: F5 tunnel → cloud SQL → xtrax → CRLF → packaged. No surprises; took minutes.
- **Nimble transfer specification received.** Jeff Soplop sent `Nimble_Energy_-_Aspen_Munis_Data_Transfer_Spec_v1.2.docx` in the Gmail thread **“Munis file for benchmarking.”** It specifies an approximately 24-month historical load followed by a daily SFTP feed. Nimble will provide the endpoint, credentials, and final automated filename pattern.
- **September 3 technical response was sent.** Verified in Gmail on October 8. The September 3 meeting was canceled; do not assume it produced implementation decisions.
- **Latest spec is v1.5**, attached to Jeff's September 28 email in the separate thread [“Munis Data Transfer Updated Spec/Final Questions”](https://mail.google.com/mail/u/0/#all/1a0ea0650168ab04). The attachment itself has not yet been reviewed in this session. Jeff followed up October 6.
- **60-day replay and separate charge components agreed in correspondence.** Jeff accepted 60 days on September 9 and requested Base Amount and Consumption Amount alongside the existing total; Kent confirmed September 18. SQL changes have not been implemented in this session.
- **Current technical blocker: Munis adjustments.** Utility Billing confirmed that corrected bills retain their original invoice number; the original bill remains and corrections/reversals are processed as adjustments. Nimble now proposes comparing Bill Amount Due and Usage rather than invoice number. Verify whether adjustments update the exact billing rows the extract reads; if not, assess an adjustment/transaction feed (possibly a third file). Do not assert that the existing feed captures corrections without database evidence.
- **Apparent overlapping periods explained by Utility Billing.** Meter-read dates and displayed bill-period dates can differ, particularly around occupancy changes/final bills. For account 01-14008540-00 / meter 55544159, the departing customer stopped July 22 and the new customer started July 23 after the monthly meter read, explaining the new customer's zero usage. This operational explanation does not establish adjustment-table behavior.
- **Jeff reply draft saved October 9.** It says Kent will verify adjustment storage and review Section 4 of v1.5 before finalizing matching/SFTP. Draft saved in the updated-spec thread; sent status not confirmed. Check Gmail before creating another reply.
- **Invoice sent: $950 for work completed to date.** Kent explicitly confirmed sending it. Earlier internal reconstruction was 15 hours at $95/hour ($1,425), but Kent adjusted the invoice; do not treat that preliminary reconstruction as the actual billed amount or measured time. Baker asked October 9 whether $950 also covered remaining work. Kent confirmed sending the reply clarifying remaining work is billed separately and promising an estimate before proceeding. Thread: [“Invoice”](https://mail.google.com/mail/u/0/#all/1a12297749bf074c).


### Nimble v1.2 findings / current proposed answers

- The billing query is limited to Munis meter services (`bsv.utbls_serv_type = 'M'`). The sample contains only `EDMD` (6,283 rows) and `STND` (8,209 rows), but this proves only what the current query/sample emits—not every code that may exist elsewhere in Munis.
- `Bill Amount Due` and `Billed Current` are each calculated as `utbls_base_amt + utbls_cons_amt`. The base and consumption components exist upstream and could be exposed separately.
- All 17,044 customer rows have `Meter Multiplier = 1.000000`; billing `Usage` is the Munis billed-usage value. Nimble should apply no additional scaling.
- `Account Status` is derived solely from `utsvm_serv_status`: `A` becomes `1`, everything else becomes `0`. All 7,203 Status 1 sample rows have the open-ended service-location date; 2,633 Status 0 rows also have that date because the date belongs to the account/customer-location relationship. Use Status 1 to identify active services.
- `Service Address City` and `Service Address Zip` are constants in the sample (`ASPN`, `81611`) and are not suitable for geocoding.
- `Alternate Meter Number` is `utsmt_remote_id`, an auxiliary service-meter/remote identifier rather than the physical meter serial. Keep `Meter Number` as the canonical meter key.
- `Usage Type` and `Usage Direction` are hard-coded to `1`; they do not convey source-system distinctions and can be ignored or removed.
- The current extract is **not a true delta**. Billing uses a manually maintained bill-date cutoff, while the customer query returns a snapshot/history set. Proposed automation: send the customer file as a full snapshot and replay a rolling billing window (initial proposal: 60 days), with Nimble matching on account, meter, and billing period. The earlier invoice-number replacement proposal is superseded by v1.5: corrected invoices retain their number, and Nimble proposes comparing amount and usage, subject to verifying adjustment visibility. A strict prior-day delta could miss corrections/rebills without a reliable Munis last-modified field.
- Approximately 24 months of history is feasible. Do not implement the recurring job until the post-meeting specification and Nimble SFTP details are confirmed.
- Hard-coded blank billing candidates for removal: `Bill Type`, `Allocation Date Date`, `Validation Rule`, `Service Current Charges`, `Show Bill`, `Rate Cost Code`, and `Bill Description`.
- Hard-coded blank/zero customer candidates for removal: `Latitude`, `Longitude`, `Payment Restriction`, `Customer Registration Code`, `Total Balance Due`, `Total Balance Past Due`, `eBill Preference`, `Meter Config`, `Parent Meter`, `eBill Configuration`, `Unused`, `Square Foot`, `Heat Type`, `PIN`, `Billing History Messaging`, `Tax Rate`, `Max Registrations`, `Account Number Display`, `Offset Meter Number`, `Meter Config Start Date`, `Secondary Account Number`, `Service Type Description`, `Commercial`, `Payment Plan Message`, and `Schedule Code`.

## Folder layout

```
aspen/
  onpremise/                # the original Windows setup, kept as reference
    exports/                # last good on-prem CSV outputs (data ends 2025-07-10)
    scripts/                # original SQL, sql_aspen.json, sftp_aspen.json, mymeter_extract.cmd, xtrax.exe
    windows_scheduler/      # screenshots of the two scheduled tasks (both currently disabled)
  cloud/                    # new setup pointing at Aspen's cloud-hosted SQL Server
    sql_params.md           # cloud SQL host / instance / db / creds
    scripts/                # cloud-targeted SQL + config + upload script
      customer_extract.sql            # full snapshot, same as on-prem
      billing_history_extract.sql     # STATIC cutoff, currently bh.utblh_bill_date >= '2026-06-01'
      sql_aspen_cloud.json            # xtrax connection config for cloud DB
      upload_to_mymeter.py            # standalone SFTP uploader — historical, MyMeter only
    exports/                # CSVs produced by running against the cloud DB
      upload/               # _05252026 gap-fill copies (MyMeter, delivered)
      nimble/               # _08102026 copies + encrypted zip for Nimble Energy
```

**The billing SQL cutoff is a static date and gets hand-edited per run.** It was `> '2025-07-10'` for the gap fill, now `>= '2026-06-01'` for the Nimble handoff. Always check and set it before extracting, and note that changing it silently changes what a "fresh extract" means. It should become a sliding window if this ever goes on a schedule.

Master credentials file: `~/Desktop/creds/aspen_co.txt` — has Sophos VPN, RDP, SQL Server, F5 portal credentials, and the openconnect commands. Always re-confirm passwords from here; `cloud/sql_params.md` has been wrong before.

## What happened, why this exists

Aspen migrated their billing DB from on-prem (`server=UTILITIES`, `db=munprod`, trusted auth) to a Tyler/CSP-managed cloud SQL Server in **mid-July 2025**. The Windows scheduled tasks kept running and reporting success against the on-prem DB, but the on-prem DB stopped receiving new data — so MyMeter got nothing new. **Last bill date in the on-prem CSV: 2025-07-10.**

The `cloud/` tree was added to fill the gap by reading from the cloud DB instead. The billing SQL has a static `> '2025-07-10'` cutoff so we send only the missed window. The customer SQL is a full snapshot (it has no incremental key — that's how the on-prem job works too).

## Network access — two distinct VPNs, don't conflate them

**VPN account correction (2026-12-01):** Aspen uses `2secure.tylerhost.net` with `4668kenth`. `ward.tylerhost.net` with `4930KHudson` belongs to a different customer. Kent confirmed the accounts/endpoints had been mixed up. Use the master Aspen credentials and `python3 cloud/scripts/connect_tyler_vpn.py` from Terminal; do not use Ward for Aspen.

**Tyler passwords expire, and F5 and SQL are now two different passwords.** Both lapsed between 2026-08-10 and 2026-10-23 (roughly 90 days). The F5 password was reset through the `2secure` web portal. That reset also pushed the new value to the SQL login `4668kenth` but left it flagged must-change (SQL error 18487 "password of the account has expired"), and SQL policy refused to re-set it to the same value (error 18463). The SQL password was therefore changed to a different value via SSMS on 2026-10-23. An expired password looks exactly like a wrong one from openconnect, so if the tunnel suddenly rejects the password, try the web portal first. After any reset, update `~/Desktop/creds/aspen_co.txt` (line 1 holds the bare SQL password; the openconnect echo lines hold the F5 one) and both password slots in `cloud/scripts/sql_aspen_cloud.json`. Note: Azure Data Studio is retired (support ended 2026-02-28); use SSMS or VS Code's MSSQL extension for interactive SQL work.

- **Tyler F5 VPN** (from Mac) — gets to the cloud SQL DB. Username + password only, no MFA. Used for SQL queries / extracts. **`openconnect --protocol=f5` against `2secure.tylerhost.net` validated working 2026-05-27 and again 2026-10-23** — fully scriptable, no group prompt, no cert workarounds. Commands at the bottom of `~/Desktop/creds/aspen_co.txt`.
- **Aspen Sophos VPN + Duo MFA** (from Mac) — gets to the Aspen on-premise *Windows server*, which holds the original scheduled tasks and has the MyMeter-allowlisted egress IP. Painful (Sophos for tunnel, Duo for RDP). Reserve for one-time setup or rare maintenance — *not* for runtime.


## Confirmed working VPN — December 1, 2026

Kent confirmed this exact command works and the Aspen VPN is up:

```bash
sudo openconnect --protocol=f5 --user=4668kenth --background 2secure.tylerhost.net
```

Run in Terminal.app. Enter the Mac password for sudo, then the current Aspen F5 password when prompted. Kent prefers this direct command over the Python helper. Aspen account is `4668kenth` on `2secure.tylerhost.net`; `4930KHudson` on `ward.tylerhost.net` is a different customer. Do not mix these accounts/endpoints. Connected status is user-confirmed for this session, not a guarantee for future sessions.

## Cloud SQL connection

See `cloud/sql_params.md` for current creds (also in `~/Desktop/creds/aspen_co.txt`, which has been more reliably correct).

- Host: `10.151.29.73` (private — only reachable while Tyler F5 is connected from the Mac)
- Named instance: `CSP9HLP28CSDB2` — SQL Browser on UDP 1434 resolves the dynamic TCP port; don't hardcode 1433
- DB: `mun4668prod`
- macOS prereqs: `msodbcsql18` + `unixodbc` + `openconnect` (all installed via Homebrew)

xtrax's `get_connection()` doesn't take extra ODBC params, so cloud config jams `TrustServerCertificate=yes;Encrypt=yes;LoginTimeout=30` into the `server` value — the ODBC driver parses it as additional `key=value` pairs.

## Running an extract

Make sure Tyler F5 is up first (see commands at the bottom of `~/Desktop/creds/aspen_co.txt`), then from the project root:

```bash
~/code/python3/xtrax/venv/bin/python ~/code/python3/xtrax/code/xtrax.py \
    -t billings \
    -f /Users/kenthudson/Code/claude/aspen/cloud/exports/AspenCo_MyMeter_Billing_History_Export.csv \
    -sql /Users/kenthudson/Code/claude/aspen/cloud/scripts/sql_aspen_cloud.json
```

Same call with `-t customers` and the customer filename for the snapshot. Both run in under a minute against the cloud DB.

**Line endings.** xtrax on macOS writes LF; on Windows it writes CRLF. MyMeter has been ingesting CRLF for years, so convert after extracting:

```bash
perl -i -pe 's/(?<!\r)\n/\r\n/' cloud/exports/*.csv
```

## Packaging a hand-off (current delivery method)

The August handoff used email/Drive. Current Nimble deliveries use SFTP as described above. For reference, the ad-hoc packaging steps were:

```bash
mkdir -p cloud/exports/<recipient>
cp cloud/exports/AspenCo_MyMeter_Billing_History_Export.csv \
   cloud/exports/<recipient>/AspenCo_MyMeter_Billing_History_Export_MMDDYYYY.csv
# same for the customer file, then:
cd cloud/exports/<recipient>
zip -q -j -P '<password>' AspenCo_MyMeter_Extracts_MMDDYYYY.zip *.csv
unzip -P '<password>' -t AspenCo_MyMeter_Extracts_MMDDYYYY.zip   # always verify
```

Both CSVs zip from ~7.5 MB down to ~1.1 MB, so email attachment limits are not a problem. macOS `zip -P` uses legacy ZipCrypto — weak, but it's the only format Windows Explorer and macOS Archive Utility open natively. `7zz` is installed if AES-256 is ever wanted, at the cost of the recipient needing 7-Zip/WinRAR/Keka. Send the password over a different channel than the attachment.

**Sanity-check every extract before sending**: row counts, `head -1` for the header, field count per row (23 billing / 56 customer), and the min/max bill date. Aspen bills monthly at month-end, so an extract run mid-month shows only a handful of records for the current month — that's normal, not truncation, but say so in the email or the recipient will report it as a bug.

## Pushing to MyMeter (historical — Aspen is leaving MyMeter)

`cloud/scripts/upload_to_mymeter.py` is a standalone paramiko uploader that adds the `MMDDYYYY` date suffix the way xtrax does and routes to `Customer/` / `Billing/`.

```bash
~/code/python3/xtrax/venv/bin/python cloud/scripts/upload_to_mymeter.py --dry-run
~/code/python3/xtrax/venv/bin/python cloud/scripts/upload_to_mymeter.py
```

**This will fail from Kent's Mac.** MyMeter's SFTP enforces a source-IP allowlist on `FTP_Aspen` — connections from non-allowlisted IPs get a TCP accept followed by an immediate close (`paramiko.ssh_exception.SSHException: Error reading SSH protocol banner`). The script works as-is once run from a machine inside Aspen's network. For ad-hoc deliveries, hand the date-suffixed files off via Drive (as we did for the gap fill) and let Aspen push them.

Why a custom uploader and not `xtrax --ftp`? Two reasons: (1) `xtrax.sftp_extracted_files` splits filenames on `\\` only — fine on Windows, broken on macOS for any path with `/`; (2) using `--ftp` would re-run the SQL extract, which we don't need when re-pushing existing files.

## Recurring schedule — design (ON HOLD as of 2026-08-10)

**Superseded — see [`docs/lightsail-hosting-design.md`](docs/lightsail-hosting-design.md).** The whole two-hop design (Mac → S3 → Aspen Windows server → SFTP) exists only to work around MyMeter's source-IP allowlist. Aspen is leaving MyMeter, so that constraint is gone. The current plan is to host the entire pipeline on a single AWS Lightsail instance under the **Cobol Group** account (not GovUS), blocked on Kent setting up that AWS profile. Text below kept for context only.

After working through the constraints, the chosen architecture was **Option B (Mac extract → S3 → Aspen Windows server forwards to MyMeter)**:

- **Mac side:** launchd job runs nightly. Brings Tyler F5 tunnel up via `openconnect` (no MFA — scriptable). Runs xtrax against cloud DB. `aws s3 cp` both dated CSVs to `s3://<bucket>/incoming/`. Tears tunnel down. All hands-off.
- **S3:** durable handoff, IAM, lifecycle policy, audit trail. Dated keys (no overwrites). Upload pattern: write `foo.csv.tmp` then rename, OR write `foo.csv` then a `foo.csv.ok` marker — Aspen side only acts on files with the marker.
- **Aspen side:** scheduled task runs every few hours. PowerShell: `aws s3 sync incoming/` → for each new file: SFTP to MyMeter (reuse existing `sftp_aspen.json` creds) → `aws s3 mv` to `processed/`. Designed to be installed once during a planned Sophos+Duo session and then never touched.

**Why not "everything on the Aspen server" (Option A)?** Simpler in code but every SQL tweak afterward requires a Sophos+Duo+RDP session. Iteration tax outweighs the setup savings.

**Why not "Mac does everything via SSH tunnel through Aspen server" (Option C)?** Requires installing OpenSSH server on the Windows box, opening inbound SSH from Kent's home IP, key management, tunnel keepalive — too much surface area for a one-person operation.

**Open implementation questions for the next session:**

1. Bucket name + AWS account to use. Probably under Kent's existing AWS (where lightsail / EC2 keys already live in `~/.ssh/config`).
2. NOPASSWD sudoers entry for openconnect (so the launchd job doesn't hit a password prompt). Scope tightly: `kenthudson ALL=(root) NOPASSWD: /opt/homebrew/bin/openconnect, /usr/bin/pkill openconnect`.
3. Where to store the F5 password for the script — macOS Keychain (`security find-generic-password -s tyler-f5 -a 4668kenth -w`) rather than plaintext.
4. Cloud billing SQL needs to switch from the static `> '2025-07-10'` cutoff to a sliding window (probably "last 60 days") before going on a schedule, otherwise each run re-ships the full backlog.
5. Monitoring: simplest pass is a CloudWatch alarm on "objects in `incoming/` older than N hours" — cheap "did this stop working?" signal that emails Kent.
6. Does the Aspen Windows server have the AWS CLI installed, or do we need to install it on the first Sophos+Duo trip? Confirm during that session.

## Pickup checklist for next session

If you (or a fresh Claude session) come back to this project:

1. Read `~/Desktop/creds/aspen_co.txt` first — has all live credentials and the openconnect commands. It has been more reliably correct than `cloud/sql_params.md`. As of 2026-10-23 (post password reset) the SQL password in `sql_aspen_cloud.json` matches line 1 of the creds file (login `4668kenth`; password stored only in the credentials file). Same login name for F5 and SQL, but **different passwords** since 2026-10-23 — see the Network access section.
2. **Bring Tyler F5 up from a real Terminal.app window, not from inside Claude Code.** `sudo` needs a TTY to prompt for the Mac password; the `!` passthrough has no TTY and fails with *"a terminal is required to read the password"*. `sudo -v` fails there for the same reason. `--background` daemonizes, so once it's up in Terminal every other tool sees the tunnel.
   ```bash
   echo '<f5-password>' | sudo openconnect --protocol=f5 --user=4668kenth --background --passwd-on-stdin 2secure.tylerhost.net
   ```
   Only the Mac password is typed; the F5 password is piped. A NOPASSWD sudoers entry would remove this friction permanently and is a prerequisite for any unattended job.
3. Confirm reachability with `pgrep -fl openconnect` and `route -n get 10.151.29.73` — the interface must be a `utun*`, not `en0`/`en1`.
   **Do not trust `nc -u -z -w 3 10.151.29.73 1434`.** UDP has no handshake, so `-z` reports "succeeded" even with the tunnel completely down (verified 2026-08-10); it only fails on an ICMP unreachable. This was documented here as the reachability check and it is wrong.
4. Set the billing SQL cutoff (see Folder layout note), then follow "Running an extract", convert to CRLF, and package per "Packaging a hand-off".
5. Check the updated-spec Gmail thread for key installation confirmation. Verify SFTP authentication and upload the three saved review files. Coordinate the backfill and daily schedule after Nimble's test ingest.
6. Tear F5 down when done — also from Terminal: `sudo pkill openconnect`.

## Environment notes

- xtrax needs `pyodbc`, `paramiko`, `openpyxl`, `typer` — all present in `~/code/python3/xtrax/venv/` (Python 3.12.6). It does **not** use pandas; a `ModuleNotFoundError: pandas` from a scratch import test is a red herring, not a broken venv.
- `msodbcsql18` registers as `ODBC Driver 18 for SQL Server`; verify with `odbcinst -q -d`.
