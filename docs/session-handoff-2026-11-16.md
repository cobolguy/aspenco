# Session handoff — November 16, 2026

Kent confirmed sending the email to Nimble/Aspen along with the revised sample files. This supersedes the earlier unsent-draft status. Sending is user-confirmed, not independently checked in Gmail.

## Delivered samples

Folder: `cloud/exports/nimble/revised_11162026/`.

- Billing: 14,458 rows, 17 columns; bill dates September 18–November 11, 2026. Run used an explicit September 17 cutoff.
- Customer: 17,148 rows, 33 columns.
- Validated exact headers, field counts, UTF-8, CRLF, and Base Amount + Consumption Amount = Bill Amount Due.
- Revised SQL and header-only examples are in `cloud/scripts/nimble/`. Original MyMeter SQL remains unchanged.

## Specification and correspondence

Reviewed Jeff's October 23 v1.6 attachment in the updated-spec thread: https://mail.google.com/mail/u/0/#all/1a0ea0650168ab04.

- Adds Base Amount and Consumption Amount; removes constant blank/zero placeholders and Usage Type/Usage Direction.
- Retains Rate Cost Code, Schedule Code, Service Type Description as blank placeholders and Alternate Meter Number as auxiliary metadata.
- Daily customer snapshot; billing replay of 60 days by bill date plus older bills with adjustments posted within the last 60 days.
- Approximately 24-month initial load.
- October 23 sent email documents database verification of charge corrections updating the extract source. Usage corrections remain unverified.

## Next steps

Await Nimble's sample/header approval, confirmation of replay/matching, and SFTP host, port, username, upload directory, authentication instructions, filename convention, and preferred delivery time/time zone. No Nimble credentials were found in the correspondence searched this session.

Implement and validate older-adjustment selection; current delivered billing sample uses bill date only. Finish usage-correction validation before production sign-off. Then coordinate historical load and hosting/daily automation. Remaining-work estimate promised to Baker remains relevant; do not infer approval or completion from sample delivery.

Tyler VPN was verified on utun8 and database extraction succeeded. Tunnel teardown was not performed or confirmed in this session.
