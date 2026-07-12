#!/bin/bash

KCD_ROOT="${KCD_ROOT:-$HOME/KCD}"
TEMPLATE="${KCD_ROOT}/k8s/grafana/grafana-us.yaml.tpl"
OUTPUT="${KCD_ROOT}/k8s/grafana/grafana-us.yaml"
KUBECTL_CONTEXT="${KUBECTL_CONTEXT:-kind-us}"
PROMETHEUS_NAMESPACE="${PROMETHEUS_NAMESPACE:-monitoring}"
PROMETHEUS_SERVICE="${PROMETHEUS_SERVICE:-prometheus}"
EU_PORT="${EU_PORT:-8080}"

IP=$(ip -4 addr show enp0s1 2>/dev/null | awk '/inet / {print $2; exit}' | cut -d/ -f1)

if [[ -z "${IP}" ]]; then
  echo "Could not find IPv4 address on enp0s1" >&2
  exit 1
fi

if [[ ! -f "${TEMPLATE}" ]]; then
  echo "Template not found: ${TEMPLATE}" >&2
  exit 1
fi

US_URL=$(
  kubectl --context "${KUBECTL_CONTEXT}" get svc "${PROMETHEUS_SERVICE}" \
    -n "${PROMETHEUS_NAMESPACE}" \
    -o jsonpath='http://{.metadata.name}.{.metadata.namespace}.svc.cluster.local:{.spec.ports[0].port}'
)

if [[ -z "${US_URL}" ]]; then
  echo "Could not resolve Prometheus US service DNS from cluster ${KUBECTL_CONTEXT}" >&2
  exit 1
fi

EU_URL="http://${IP}:${EU_PORT}"

sed \
  -e "s|__PROMETHEUS_US_URL__|${US_URL}|g" \
  -e "s|__PROMETHEUS_EU_URL__|${EU_URL}|g" \
  "${TEMPLATE}" > "${OUTPUT}"

echo "Rendered ${OUTPUT}:"
echo "  Prometheus US: ${US_URL}"
echo "  Prometheus EU: ${EU_URL}"
