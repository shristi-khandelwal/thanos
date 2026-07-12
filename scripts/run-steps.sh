#!/bin/bash

KCD_ROOT="${KCD_ROOT:-$HOME/KCD}"

YELLOW='\033[33m'
RESET='\033[0m'
DIM='\033[2m'

# Add commands here — one per line, run in order on Enter.
COMMANDS=(
  "kind get clusters"
  "kubectl --context kind-us get nodes"
  "kubectl --context kind-eu get nodes"
  "yq eval -C '.' ~/KCD/k8s/prometheus/prometheus-eu.yaml | less -R"
  "kubectl --context kind-eu apply -f ${KCD_ROOT}/k8s/prometheus/prometheus-eu.yaml"
  "timeout 2 kubectl --context kind-eu get pods -n monitoring -w || true"
  "yq eval -C '.' ~/KCD/k8s/exporters/node-exporter.yaml | less -R"
  "kubectl --context kind-eu apply -f ${KCD_ROOT}/k8s/exporters/node-exporter.yaml"
  "timeout 2 kubectl --context kind-eu get pods -n monitoring -w || true"
  "yq eval -C '.' ~/KCD/k8s/prometheus/prometheus-us.yaml | less -R"
  "kubectl --context kind-us apply -f ${KCD_ROOT}/k8s/prometheus/prometheus-us.yaml"
  "timeout 2  kubectl --context kind-us get pods -n monitoring -w || true"
  "yq eval -C '.' ~/KCD/k8s/exporters/node-exporter.yaml | less -R"
  "kubectl --context kind-us apply -f ${KCD_ROOT}/k8s/exporters/node-exporter.yaml"
  "timeout 2  kubectl --context kind-us get pods -n monitoring -w || true"
  "bash ~/KCD/scripts/set-grafana-datasource-endpoints.sh"
  "yq eval -C '.' ~/KCD/k8s/grafana/grafana-us.yaml | less -R"
  "kubectl --context kind-us apply -f ${KCD_ROOT}/k8s/grafana/grafana-us.yaml"
  "timeout 2  kubectl --context kind-us get pods -n monitoring -w || true"
  "echo http://$(ip -4 addr show enp0s1 2>/dev/null | awk '/inet / {print $2; exit}' | cut -d/ -f1)/grafana/connections/datasources"
  "echo 'Problem #1: Global view'"
  "echo http://$(ip -4 addr show enp0s1 2>/dev/null | awk '/inet / {print $2; exit}' | cut -d/ -f1)/grafana/d/kcd-node-exporter/node-exporter?from=now-5m&to=now"
  "echo 'Problem #2: No High Availability'"
  "kubectl --context kind-eu get pods -n monitoring"
  "echo 'Problem #3: Storage and retention"

)

wait_for_enter() {
  echo -ne "${1} ${DIM}${RESET}"
  read -r </dev/tty
  echo
}

for i in "${!COMMANDS[@]}"; do
  num=$((i + 1))
  cmd="${COMMANDS[$i]}"

  wait_for_enter "${num}) ${YELLOW}${cmd}${RESET}"

  bash -c "${cmd}"
  status=$?

  if [[ ${status} -ne 0 ]]; then
    echo "Command failed (exit ${status})."
  fi

  echo
done

