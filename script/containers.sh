#!/usr/bin/env bash
# usage: containers.sh start <num_hosts> | stop
source "$(dirname "$0")/lab.conf"

usage() {
  echo "usage: $0 start <num_hosts 1-$MAX_HOSTS> | stop" >&2
  exit 1
}

case "${1:-}" in
start)
  N=${2:-}
  if ! [[ $N =~ ^[0-9]+$ ]] || ((N < 1 || N > MAX_HOSTS)); then
    usage
  fi

  if [[ -n $(podman ps -aq --filter name='^lab-') ]]; then
    echo "lab containers already exist, run: $0 stop" >&2
    exit 1
  fi

  for i in $(seq 1 "$N"); do
    podman run -d --name "lab-$(printf '%02d' "$i")" \
      -p "$((SSH_BASE + i)):22" \
      -p "$((WEB_BASE + i)):$((WEB_BASE + i))" \
      "$IMAGE" >/dev/null
  done

  # needed for hyperfine --prepare, wait until sshd is running on every container (give up after 10s)
  for i in $(seq 1 "$N"); do
    tries=0
    until ssh -i "$KEY" -o BatchMode=yes -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=2 \
      -p "$((SSH_BASE + i))" "$REMOTE_USER@$TARGET" true 2>/dev/null; do
      tries=$((tries + 1))
      if ((tries >= 50)); then
        echo "host $i: sshd not ready after ~10 s" >&2
        exit 1
      fi
      sleep 0.2
    done
  done

  echo -e "started $N containers\n"
  ;;
stop)
  podman ps -aq --filter name='^lab-' | xargs -r podman rm -f >/dev/null
  echo -e "removed all lab containers\n"
  ;;
*)
  usage
  ;;
esac
