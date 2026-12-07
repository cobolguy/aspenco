# Nimble v1.6 review extracts — November 16, 2026

Separate review queries preserve the existing MyMeter queries. Billing has 17 columns; customer has 33. Header-only CSVs show the proposed field order; they contain no account data.

Billing adds Base Amount and Consumption Amount directly from Munis. Both queries remove constant blank/zero placeholders except Rate Cost Code, Schedule Code, and Service Type Description. Billing also removes Usage Type and Usage Direction. Alternate Meter Number remains.

These queries have not been executed against Munis. The Tyler route was through en1, not a VPN, on November 16. Billing explicitly retains the June 1, 2026 sample cutoff as a declared parameter; set it deliberately before a sample run. This is not the production replay query. Older bills with adjustments posted in the last 60 days still require a validated selection predicate, and usage corrections remain unverified. The customer query retains the existing service-location stop-date filter (> January 1, 2023).

Next: connect Tyler F5, generate samples with these queries using a separate xtrax configuration, check counts/field widths/date range and CRLF, and obtain Nimble approval of exact headers. Do not replace original exports with header-only files. Production requires the 60-day bill-date replay plus older recently adjusted bills, usage validation, SFTP details, hosting, and scheduling. Historical load is approximately 24 months ending at go-live.

Source: Jeff Soplop's October 23 email and attached v1.6 in Gmail thread https://mail.google.com/mail/u/0/#all/1a0ea0650168ab04. It lists SFTP credentials and automated naming as open items. No credentials were found in searched Nimble correspondence on November 16. An unsent reply-all draft requesting connection details and confirming the proposed changes was created November 16.

## Fresh sample run completed November 16

Tyler F5 verified on utun8. Revised queries executed successfully using xtrax connection/output functions with credentials checked against the master file. Outputs are in `cloud/exports/nimble/revised_11162026/`, with `validation.json`. Billing used an explicit September 17, 2026 cutoff for a 60-day sample: 14,458 rows, 17 columns, bill dates September 18 through November 11. Customer snapshot: 17,148 rows, 33 columns. Exact headers, row field counts, UTF-8, CRLF, and base plus consumption reconciliation passed. No files sent or attached to email. Draft updated to request SFTP and explain remaining validation. Historical June cutoff in review SQL remains unchanged; execution substituted the sample cutoff in memory. Older-adjustment replay and usage validation remain outstanding.

## December 1 database validation

Usage corrections now verified against the August 10 pre-adjustment extract: invoice 1672104 / meter 055544163 changed 79,000 to 31,000 after a posted -48,000 usage adjustment. No From/To change in 67 compared adjusted rows on 56 invoices; this is observed behavior, not an immutability guarantee. See ignored local evidence `cloud/validation/2026-12-01/findings.txt`.

`billing_history_replay.sql` implements the reviewed 60-day bill-date OR recently posted metered-adjustment selection and has been executed for Dec 1. Output in `cloud/exports/nimble/review_12012026/`: 14,513 rows including 65 older rows on 54 invoices. `customer_extract_candidate.sql` proposes Service Record ID, Meter Record Type, Service Start Date and Service End Date, and preserves rows with missing billing addresses. These customer schema changes require Nimble approval; original approved queries remain separate. Source investigation explains sample duplicates and unmatched records; details and limitations are in findings.txt.

## December 7 delivery update

Jeff approved the customer candidate in v1.9 and requested the three saved December 1 review files for test ingest. Kent confirmed sending the dedicated SFTP public key. Await Nimble key installation, verify authentication, then upload the saved files. See the current delivery status in the root AGENTS.md or CLAUDE.md.
