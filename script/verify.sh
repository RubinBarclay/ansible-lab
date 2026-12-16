#!/usr/bin/env bash
# usage: verify.sh <num_hosts>
source "$(dirname "$0")/lab.conf"

N=${1:?usage: $0 <num_hosts>}
failed=0

for i in $(seq 1 "$N"); do
  port=$((WEB_BASE + i))
  expected="<h1>Container #$i</h1>"
  if curl -sf --max-time 5 "http://$TARGET:$port/" | grep -qF "$expected"; then
    echo "host $i ok (port $port)"
  else
    echo "host $i FAILED (port $port)" >&2
    failed=$((failed + 1))
  fi
done

echo "verified: $((N - failed))/$N ok"
exit $((failed > 0))
