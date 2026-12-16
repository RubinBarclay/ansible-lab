#!/usr/bin/env bash
# usage: gen-inventory.sh <num_hosts> > inventory.ini
source "$(dirname "$0")/lab.conf"
N=${1:?usage: $0 <num_hosts>}

echo "[web]"
for i in $(seq 1 "$N"); do
  printf 'lab-%02d ansible_host=%s ansible_port=%d web_port=%d container_id=%d\n' \
    "$i" "$TARGET" "$((SSH_BASE + i))" "$((WEB_BASE + i))" "$i"
done
echo
echo "[web:vars]"
echo "ansible_user=$REMOTE_USER"
echo "ansible_ssh_private_key_file=$KEY"
echo "ansible_python_interpreter=/usr/bin/python3"
