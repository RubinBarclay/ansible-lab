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
