#!/bin/bash
# Print the manual steps required to complete DNSSEC at Namecheap.
# Usage: ./dnssec-instructions.sh <domain>
#
# Reads the saved DNSSEC details from .dns-state/<domain>/dnssec.json
# and shows the exact values to paste into Namecheap's DS record form.

set -euo pipefail
case "${1:-}" in -h|--help) sed -n '2,${/^#/!q;s/^# \{0,1\}//p;}' "$0"; exit 0;; esac
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib.sh"

DOMAIN="${1:-}"
[ -z "$DOMAIN" ] && { echo "Usage: $0 <domain>"; exit 1; }
DIR="$(state_dir "$DOMAIN")"

if [ ! -f "${DIR}/dnssec.json" ]; then
  echo "ERROR: no dnssec.json found. Run harden.sh first." >&2
  exit 1
fi

python3 <<EOF
import json
d = json.load(open("${DIR}/dnssec.json"))

ALG = {
    1: 'RSAMD5',
    5: 'RSASHA1',
    7: 'RSASHA1-NSEC3-SHA1',
    8: 'RSASHA256',
    10: 'RSASHA512',
    13: 'ECDSAP256SHA256',
    14: 'ECDSAP384SHA384',
    15: 'ED25519',
    16: 'ED448',
}
DTYPE = {1: 'SHA-1', 2: 'SHA-256', 4: 'SHA-384'}

# CF returns these as ints sometimes, strings other times — normalize
alg_n = int(d.get('algorithm', 0)) if d.get('algorithm') is not None else 0
dt_n  = int(d.get('digest_type', 0)) if d.get('digest_type') is not None else 0

print("═══════════════════════════════════════════════════════════════")
print("  DNSSEC — Manual step at Namecheap (one-time per domain)")
print("═══════════════════════════════════════════════════════════════")
print()
print(f"Domain: $DOMAIN")
print()
print("1. Open: https://ap.www.namecheap.com/domains/list/")
print(f"2. Click 'Manage' next to $DOMAIN")
print("3. Go to the 'Advanced DNS' tab")
print("4. Find the 'DNSSEC' toggle — turn it ON")
print("5. Click 'Add new record', then enter EXACTLY these values:")
print()
print(f"   ┌─ Key Tag      : {d.get('key_tag')}")
print(f"   ├─ Algorithm    : {alg_n}  ({ALG.get(alg_n, 'unknown')})")
print(f"   ├─ Digest Type  : {dt_n}   ({DTYPE.get(dt_n, 'unknown')})")
print(f"   └─ Digest       : {d.get('digest')}")
print()
print("6. Click the checkmark to save.")
print()
print(f"After saving, propagation takes ~60 minutes. Verify with:")
print(f"  curl -sH 'accept: application/dns-json' \\\\")
print(f"    'https://1.1.1.1/dns-query?name={'$DOMAIN'}&type=DS' | python3 -m json.tool")
print()
print("Then check the chain of trust at:")
print(f"  https://dnsviz.net/d/$DOMAIN/dnssec/")
print(f"  https://dnssec-analyzer.verisignlabs.com/$DOMAIN")
print()
print("═══════════════════════════════════════════════════════════════")
print()
print("Alternative: full DS record string (copy as one line):")
print(f"  $DOMAIN. 3600 IN DS {d.get('key_tag')} {alg_n} {dt_n} {d.get('digest')}")
print()
EOF
