#!/usr/bin/env bash

# Parallel variant of shell script: Configure N hosts, in groups of P at a time
# usage: ./parallel.sh <num_hosts> <parallel>

source "$(dirname "$0")/lab.conf"

N=${1:?required: $0 <num_hosts> [parallel]}

# max simultaneous configurations (default value 5 same as Ansible)
PARALLEL=${2:-5}

# -i lab_key : SSH auth key
# -o StrictHostKeyChecking=no : prevent confirmation prompt that hangs script
# -o UserKnownHostsFile : dont read/write to known_hosts
# -o LogLevel=ERROR : Hide warnings, not errors
# -o BatchMode=yes : dont ask for passwords
# -o ConnectTimeout=5 : timeout after 5s
SSH_OPTS=(-i "$KEY" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o BatchMode=yes -o ConnectTimeout=5)

configure_host() {
  local i=$1
  local ssh_port=$((SSH_BASE + i))
  local web_port=$((WEB_BASE + i))
  local remote=("${SSH_OPTS[@]}" -p "$ssh_port" "$REMOTE_USER@$TARGET")

  # Step 1: install nginx (from cached package, no apt-get update)
  ssh "${remote[@]}" "sudo apt-get install -y nginx" >/dev/null || return 1

  # Step 2. create a unique index.html and transfer it
  sed -e "s/__ID__/$i/g" -e "s/__PORT__/$web_port/g" "$TEMPLATE" |
    ssh "${remote[@]}" "sudo tee /var/www/html/index.html >/dev/null" || return 1

  # Step 3: set a unique listen port
  ssh "${remote[@]}" "sudo sed -i 's/listen 80 /listen ${web_port} /; s/listen \[::\]:80 /listen [::]:${web_port} /' /etc/nginx/sites-available/default" || return 1

  # Step 4: start nginx (no systemd, reload if already running)
  ssh "${remote[@]}" "sudo nginx -s reload 2>/dev/null || sudo nginx" || return 1
}

tmp=$(mktemp -d)

# Host config, failures are tallied with temp files
run_host() {
  if configure_host "$1"; then
    echo "host $1 ok"
  else
    echo "host $1 FAILED" >&2
    touch "$tmp/failed-$1"
  fi
}

# Parallelism logic
# When less than P configurations are happening, start a new config
# Sliding window effect, same as Ansible.
# Ansible forks work task-wise however
for i in $(seq 1 "$N"); do
  while (($(jobs -rp | wc -l) >= PARALLEL)); do
    wait -n # a slot frees up when any running job finishes
  done
  run_host "$i" & # fill free slot
done
wait # wait for the remaining jobs

failed=$(find "$tmp" -name 'failed-*' | wc -l)
rm -rf "$tmp"
echo "failed: $failed/$N"
exit $((failed > 0))
