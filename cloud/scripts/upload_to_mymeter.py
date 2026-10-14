"""Push the cloud-extracted Aspen CSVs to MyMeter SFTP, matching the naming
convention xtrax uses on the original on-prem job: each file gets an MMDDYYYY
date suffix inserted before the extension, and lands under Customer/ or Billing/.

Usage:
    python upload_to_mymeter.py
    python upload_to_mymeter.py --dry-run   # show what would be uploaded
"""

import argparse
import json
import os
import sys
from datetime import datetime

import paramiko

HERE = os.path.dirname(os.path.abspath(__file__))
EXPORTS_DIR = os.path.normpath(os.path.join(HERE, "..", "exports"))
ONPREM_SFTP_CFG = "/Users/kenthudson/Code/claude/aspen/onpremise/scripts/sftp_aspen.json"

UPLOADS = [
    ("AspenCo_MyMeter_Customer_Export.csv", "Customer"),
    ("AspenCo_MyMeter_Billing_History_Export.csv", "Billing"),
]


def dated_name(filename: str) -> str:
    base, ext = os.path.splitext(filename)
    return f"{base}_{datetime.now().strftime('%m%d%Y')}{ext}"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    with open(ONPREM_SFTP_CFG) as f:
        cfg = json.load(f)["sftp"]

    plan = []
    for local_name, remote_dir in UPLOADS:
        local_path = os.path.join(EXPORTS_DIR, local_name)
        if not os.path.isfile(local_path):
            sys.exit(f"missing: {local_path}")
        remote_path = f"{remote_dir}/{dated_name(local_name)}"
        plan.append((local_path, remote_path, os.path.getsize(local_path)))

    print(f"host: {cfg['hostName']}:{cfg['hostPort']}  user: {cfg['user']}")
    for local, remote, size in plan:
        print(f"  {local}  ->  {remote}  ({size:,} bytes)")

    if args.dry_run:
        return

    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    client.connect(
        cfg["hostName"],
        port=cfg["hostPort"],
        username=cfg["user"],
        password=cfg["password"],
        timeout=30,
        banner_timeout=30,
        auth_timeout=30,
    )
    try:
        sftp = client.open_sftp()
        for local, remote, _ in plan:
            print(f"uploading {remote} ...", flush=True)
            sftp.put(local, remote)
            attrs = sftp.stat(remote)
            print(f"  done ({attrs.st_size:,} bytes on server)")
        sftp.close()
    finally:
        client.close()


if __name__ == "__main__":
    main()
