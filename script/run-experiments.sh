#!/usr/bin/env bash
# usage: [HOSTS=5,15,30] run-experiments.sh [runs]

set -euo pipefail
source "$(dirname "$0")/lab.conf"
cd "$LAB_DIR"

RUNS=${1:-1}
HOSTS=${HOSTS:-5,15,30}
RESULTS="results/$(date +%Y%m%d-%H%M%S)-H_${HOSTS//,/_}-R_${RUNS}"
mkdir -p "$RESULTS"

# Data for Method section (versions, dates etc.) and line count
{
  date
  uname -a
  nproc
  free -h
  podman --version
  ansible --version | head -1
  hyperfine --version
  bash --version | head -1
} >"$RESULTS/environment.txt" 2>&1
wc -l script/sequential.sh script/parallel.sh \
  ansible/playbook.yml ansible/templates/index.html.j2 >"$RESULTS/loc.txt"

# Verification log helper func
# verify_summary <label> <logfile> <expected_checks>
verify_summary() {
  local checked
  checked=$(grep -c '^verified:' "$2" || true)
  echo -e ">> verification ($1): $checked of $3 runs checked, all hosts ok\n"
}

# Run included tests for each host count
for n in ${HOSTS//,/ }; do

  # Generate inventory for each host count
  ./script/gen-inventory.sh "$n" >"ansible/inventory-$n.ini"

  # Commands for tests
  RESET="{ ./script/containers.sh stop; ./script/containers.sh start $n; } >> $RESULTS/prepare.log 2>&1"
  SEQ="./script/sequential.sh $n"
  PAR="./script/parallel.sh $n 5"
  ANS="ANSIBLE_CONFIG=ansible/ansible.cfg ansible-playbook -i ansible/inventory-$n.ini ansible/playbook.yml"

  # Hyperfine flags
  # --runs : run each scenario N times
  # --ignore-failure : prevent abort on failures
  # --prepare : reset containers (stop, start)
  # --export-csv/json : write data to files
  # -n : command or script to run

  # Test 1: Scale test
  echo -e "=== scale test, $n hosts ===\n"

  # hyperfine --runs "$RUNS" --ignore-failure \
  hyperfine --runs "$RUNS" \
    --prepare "$RESET" \
    --conclude "./script/verify.sh $n >> $RESULTS/verify-scale-$n.log 2>&1" \
    --export-json "$RESULTS/scale-$n.json" \
    -n sequential "$SEQ" \
    -n parallel "$PAR" \
    -n ansible "$ANS"
  echo

  verify_summary "scale, $n hosts" "$RESULTS/verify-scale-$n.log" $((3 * RUNS))

  # Test 2: Idempotent re-run. Configure once (untimed), then time the second run
  echo -e "=== re-run test, $n hosts ===\n"

  hyperfine --runs "$RUNS" \
    --prepare "$RESET; $SEQ >/dev/null" \
    --prepare "$RESET; $PAR >/dev/null" \
    --prepare "$RESET; $ANS >/dev/null" \
    --conclude "./script/verify.sh $n >> $RESULTS/verify-rerun-$n.log 2>&1" \
    --export-json "$RESULTS/rerun-$n.json" \
    -n sequential "$SEQ" \
    -n parallel "$PAR" \
    -n ansible "$ANS"
  echo

  verify_summary "re-run, $n hosts" "$RESULTS/verify-rerun-$n.log" $((3 * RUNS))

done

# Test 3: Ansible settings sweep (forks x strategy, then serial), largest host count only
SETTINGS_N=$(printf '%s\n' ${HOSTS//,/ } | sort -n | tail -1)
RESET="{ ./script/containers.sh stop; ./script/containers.sh start $SETTINGS_N; } >> $RESULTS/prepare.log 2>&1"

echo -e "=== ansible settings sweep, $SETTINGS_N hosts ===\n"

# forks: default (5, fixed) / half / full of $SETTINGS_N. sort -un dedups
# the small-$SETTINGS_N edge case where half collides with the default.
mapfile -t FORKS_VALUES < <(printf '%s\n' 5 "$((SETTINGS_N / 2))" "$SETTINGS_N" | sort -un)
# serial has no CLI flag -- needs ansible/playbook-serial.yml (templated serial: key)
# default (5) / half only. full == no serial at all, same redundant case as above
mapfile -t SERIAL_VALUES < <(printf '%s\n' 5 "$((SETTINGS_N / 2))" | sort -un)

# One hyperfine call for every cell (forks x strategy, then serial), same as
# Test 1/2's -n sequential/parallel/ansible -- single comparison table and a
# single verify log instead of one hyperfine invocation per cell
SETTINGS_ARGS=()
for forks in "${FORKS_VALUES[@]}"; do
  for strategy in linear free; do
    # forks=5 + linear = cfg default, same as Test 1's ansible entry. skip it
    if [ "$forks" = 5 ] && [ "$strategy" = linear ]; then
      continue
    fi
    # strategy has no CLI flag either (ansible-core 2.21) -- ANSIBLE_STRATEGY env var
    cmd="ANSIBLE_CONFIG=ansible/ansible.cfg ANSIBLE_STRATEGY=$strategy ansible-playbook -i ansible/inventory-$SETTINGS_N.ini --forks $forks ansible/playbook.yml"
    SETTINGS_ARGS+=(-n "f${forks}-${strategy}" "$cmd")
  done
done
for serial_n in "${SERIAL_VALUES[@]}"; do
  cmd="ANSIBLE_CONFIG=ansible/ansible.cfg ansible-playbook -i ansible/inventory-$SETTINGS_N.ini -e serial_size=$serial_n ansible/playbook-serial.yml"
  SETTINGS_ARGS+=(-n "serial$serial_n" "$cmd")
done

hyperfine --runs "$RUNS" \
  --prepare "$RESET" \
  --conclude "./script/verify.sh $SETTINGS_N >> $RESULTS/verify-settings-$SETTINGS_N.log 2>&1" \
  --export-json "$RESULTS/settings-$SETTINGS_N.json" \
  "${SETTINGS_ARGS[@]}"
echo

verify_summary "settings, $SETTINGS_N hosts" "$RESULTS/verify-settings-$SETTINGS_N.log" $((${#SETTINGS_ARGS[@]} / 3 * RUNS))

# Remove all containers after tests are done
./script/containers.sh stop

# per-run data: convert all hyperfine data to CSV
for scenario in scale rerun; do
  echo 'tool,hosts,mean,stddev,median,min,max,user,system' >"$RESULTS/$scenario-summary.csv"
  echo 'tool,hosts,run,seconds,exit_code' >"$RESULTS/$scenario-runs.csv"
  for n in ${HOSTS//,/ }; do
    f="$RESULTS/$scenario-$n.json"
    jq -r --arg n "$n" '.results[]
        | [.command, $n, .mean, .stddev, .median, .min, .max, .user, .system]
        | @csv' "$f" >>"$RESULTS/$scenario-summary.csv"
    jq -r --arg n "$n" '.results[] as $r
        | range(0; ($r.times | length)) as $k
        | [$r.command, $n, $k + 1, $r.times[$k], $r.exit_codes[$k]]
        | @csv' "$f" >>"$RESULTS/$scenario-runs.csv"
  done
done

echo "results in $RESULTS"
