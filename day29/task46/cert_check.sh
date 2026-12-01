#!/bin/bash
# How to run: ./cert_check.sh <host>
max_wait=5
if [ $# -ne 1 ]; then
    echo "Usage: ./cert_check.sh <host>" >&2
    exit 3
fi
host="$1"
error=$(curl -sS -o /dev/null "https://$host/" --max-time "$max_wait" 2>&1)
code=$?
reason=$(echo "$error" | head -n 1 | cut -d' ' -f3-)
if [ "$code" -eq 60 ];then
    echo "CRITICAL: $host certificate is not trusted: $reason"
    exit 2
elif [ "$code" -ne 0 ]; then
    echo "CRITICAL: $host has no HTTPS connection (curl code $code)"
    exit 2
else
    echo "OK: $host certificate is trusted"
    exit 0
fi
