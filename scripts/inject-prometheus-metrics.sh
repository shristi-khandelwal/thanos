#!/bin/bash
set -euo pipefail

KCD_ROOT="${KCD_ROOT:-$HOME/KCD}"
HOURS="${HOURS:-6}"
PROM_IMAGE="${PROM_IMAGE:-prom/prometheus:v2.53.0}"
NAMESPACE="${NAMESPACE:-monitoring}"

usage() {
  cat <<EOF
Usage: $0 [eu|us|both]

Manually inject ${HOURS}h of fake container_memory_working_set_bytes into Prometheus.
Prometheus must already be running. This restarts the pod once to load the data.

Re-apply k8s/prometheus/prometheus-<cluster>.yaml to return to a clean deployment spec.
EOF
  exit 1
}

inject_cluster() {
  local cluster="$1"
  local context="kind-${cluster}"
  local image="kcd/prom-fake-data:${cluster}"
  local workdir
  workdir="$(mktemp -d)"
  local metrics_file="${workdir}/metrics.txt"
  local blocks_dir="${workdir}/blocks"

  if ! kubectl --context "${context}" get deployment prometheus -n "${NAMESPACE}" >/dev/null 2>&1; then
    echo "Prometheus is not deployed on ${context}. Apply the manifest first." >&2
    exit 1
  fi

  echo "==> Generating ${HOURS}h of fake memory metrics for cluster ${cluster}"
  python3 "${KCD_ROOT}/k8s/prometheus/fake-metrics/generate-openmetrics.py" \
    --cluster "${cluster}" \
    --hours "${HOURS}" \
    --output "${metrics_file}"

  mkdir -p "${blocks_dir}"
  chmod 777 "${blocks_dir}"
  echo "==> Building TSDB blocks with promtool"
  docker run --rm \
    --user 0:0 \
    --entrypoint promtool \
    -v "${metrics_file}:/metrics.txt:ro" \
    -v "${blocks_dir}:/blocks" \
    "${PROM_IMAGE}" \
    tsdb create-blocks-from openmetrics /metrics.txt /blocks

  echo "==> Building loader image ${image}"
  cat > "${workdir}/Dockerfile" <<EOF
FROM busybox:1.36
COPY blocks/ /blocks/
EOF
  docker build -t "${image}" "${workdir}"

  echo "==> Loading image into kind cluster ${cluster}"
  kind load docker-image "${image}" --name "${cluster}"

  echo "==> Injecting data (one-time init container + pod restart)"
  kubectl --context "${context}" patch deployment prometheus -n "${NAMESPACE}" --type=strategic -p="
spec:
  template:
    spec:
      initContainers:
        - name: load-fake-metrics
          image: ${image}
          imagePullPolicy: IfNotPresent
          command: [\"sh\", \"-c\", \"cp -a /blocks/. /prometheus/\"]
          volumeMounts:
            - name: data
              mountPath: /prometheus
"

  kubectl --context "${context}" rollout restart deployment/prometheus -n "${NAMESPACE}"
  kubectl --context "${context}" rollout status deployment/prometheus -n "${NAMESPACE}" --timeout=180s

  rm -rf "${workdir}"
  echo "==> Done: ${cluster} has ${HOURS}h of fake container_memory_working_set_bytes"
  echo "    Re-apply k8s/prometheus/prometheus-${cluster}.yaml to remove the loader init container."
}

target="${1:-}"
[[ -z "${target}" ]] && usage

case "${target}" in
  eu) inject_cluster eu ;;
  us) inject_cluster us ;;
  both)
    inject_cluster eu
    inject_cluster us
    ;;
  *) usage ;;
esac
