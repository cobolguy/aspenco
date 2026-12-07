#!/usr/bin/env python3
"""Run from Terminal.app; load the saved F5 password without displaying it."""
import re
import subprocess
from pathlib import Path

credentials = Path.home() / 'Desktop/creds/aspen_co.txt'
match = re.search(r'^Current Password:\s*(\S[^\r\n]*)', credentials.read_text(), re.MULTILINE)
if not match:
    raise SystemExit('Current Password not found in the master credentials file.')
password = match.group(1).strip()
subprocess.run(['sudo', '-v'], check=True)
result = subprocess.run(
    ['sudo', '/opt/homebrew/bin/openconnect', '--protocol=f5',
     '--user=4668kenth', '--background', '--passwd-on-stdin', '2secure.tylerhost.net'],
    input=password + '\n', text=True,
)
raise SystemExit(result.returncode)
