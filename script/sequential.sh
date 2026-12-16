#!/usr/bin/env bash

# Sequential variant of shell script: One host at a time

N=${1:?required: $0 <num_hosts>}
LAB_DIR="$HOME/ansible-lab"
KEY="$LAB_DIR/ssh/lab_key"
INDEX="$LAB_DIR/web/index.html"
TARGET=127.0.0.1
REMOTE_USER=lab

SSH_BASE=9000 # host i -> SSH port 9000+i
WEB_BASE=9100 # host i -> web port 9100+i (WSL and container will use the same e.g. 9101:9101)

# -i lab_key : SSH auth key
# -o StrictHostKeyChecking=no : prevent confirmation prompt that hangs script
# -o UserKnownHostsFile : dont read/write to known_hosts
# -o LogLevel=ERROR : Hide warnings, not errors
# -o BatchMode=yes : dont ask for passwords
# -o ConnectTimeout=5 : timeout after 5s
SSH_OPTS=(-i "$KEY" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o BatchMode=yes -o ConnectTimeout=5-)

configure_host() {
  local i=$1
  local ssh_port=$((SSH_BASE + i))
  local web_port=$((WEB_BASE + i))
  local remote=("${SSH_OPTS[@]}" -p "$ssh_port" "$REMOTE_USER@$TARGET")

  # Step 1: install nginx (from cached package, no apt-get update)
  ssh "${remote[@]}" "sudo apt-get install -y nginx" >/dev/null || return 1

  # Step 2: transfer index.html
  ssh "${remote[@]}" "sudo tee /var/www/html/index.html >/dev/null" <"$INDEX" || return 1

  # Step 3: set a unique listen port
  ssh "${remote[@]}" "sudo sed -i 's/listen 80 /listen ${web_port} /; s/listen \[::\]:80 /listen [::]:${web_port} /' /etc/nginx/sites-available/default" || return 1

  # Step 4:  start nginx (no systemd: use the binary; reload if already running)
  ssh "${remote[@]}" "sudo nginx -s reload 2>/dev/null || sudo nginx" || return 1
}

failed=0
for i in $(seq 1 "$N"); do
  if configure_host "$i"; then
    echo "host $i ok"
  else
    echo "host $i FAILED" >&2
    failed=$((failed + 1))
  fi
done
echo "failed: $failed/$N"
exit $((failed > 0))
