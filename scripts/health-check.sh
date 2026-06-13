#!/usr/bin/env bash
# health-check.sh — Post-deploy verification for EKS platform baseline
# Usage: ./scripts/health-check.sh <cluster-name> <region>

set -euo pipefail

CLUSTER_NAME="${1:-}"
AWS_REGION="${2:-eu-west-1}"
FAIL=0

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

ok()   { echo -e "${GREEN}[OK]${NC}    $*"; }
fail() { echo -e "${RED}[FAIL]${NC}  $*"; FAIL=1; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $*"; }

if [[ -z "$CLUSTER_NAME" ]]; then
  echo "Usage: $0 <cluster-name> [region]"
  exit 1
fi

echo ""
echo "========================================================"
echo "  EKS Platform Health Check: $CLUSTER_NAME"
echo "========================================================"
echo ""

# Update kubeconfig
echo "--- Configuring kubectl context ---"
aws eks update-kubeconfig \
  --region "$AWS_REGION" \
  --name "$CLUSTER_NAME" \
  --alias "$CLUSTER_NAME" 2>/dev/null

echo ""
echo "--- Node Health ---"
NODES_READY=$(kubectl get nodes --no-headers | grep -c " Ready " || true)
NODES_TOTAL=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')

if [[ "$NODES_READY" -eq "$NODES_TOTAL" ]] && [[ "$NODES_TOTAL" -gt 0 ]]; then
  ok "All $NODES_TOTAL nodes are Ready"
else
  fail "Only $NODES_READY/$NODES_TOTAL nodes are Ready"
  kubectl get nodes
fi

echo ""
echo "--- Core Add-ons (kube-system) ---"

check_deployment() {
  local ns="$1"
  local name="$2"
  local ready
  ready=$(kubectl get deployment "$name" -n "$ns" \
    -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")
  local desired
  desired=$(kubectl get deployment "$name" -n "$ns" \
    -o jsonpath='{.spec.replicas}' 2>/dev/null || echo "?")

  if [[ "$ready" == "$desired" ]] && [[ "$desired" != "0" ]]; then
    ok "$ns/$name  ($ready/$desired replicas ready)"
  else
    fail "$ns/$name  ($ready/$desired replicas ready)"
  fi
}

check_daemonset() {
  local ns="$1"
  local name="$2"
  local desired ready
  desired=$(kubectl get daemonset "$name" -n "$ns" \
    -o jsonpath='{.status.desiredNumberScheduled}' 2>/dev/null || echo "0")
  ready=$(kubectl get daemonset "$name" -n "$ns" \
    -o jsonpath='{.status.numberReady}' 2>/dev/null || echo "0")

  if [[ "$ready" == "$desired" ]] && [[ "$desired" != "0" ]]; then
    ok "$ns/$name (daemonset: $ready/$desired ready)"
  else
    fail "$ns/$name (daemonset: $ready/$desired ready)"
  fi
}

check_deployment kube-system aws-load-balancer-controller
check_deployment external-dns external-dns
check_deployment cert-manager cert-manager
check_deployment cert-manager cert-manager-webhook
check_deployment datadog datadog-cluster-agent
check_deployment kube-system reloader-reloader
check_daemonset  datadog datadog

echo ""
echo "--- WAF Association ---"
ALB_ARN=$(aws elbv2 describe-load-balancers \
  --query "LoadBalancers[?contains(LoadBalancerName, '${CLUSTER_NAME}')].LoadBalancerArn" \
  --output text --region "$AWS_REGION" 2>/dev/null | head -1)

if [[ -n "$ALB_ARN" ]]; then
  WAF_ARN=$(aws wafv2 get-web-acl-for-resource \
    --resource-arn "$ALB_ARN" \
    --region "$AWS_REGION" \
    --query 'WebACL.ARN' --output text 2>/dev/null || echo "")
  if [[ -n "$WAF_ARN" ]] && [[ "$WAF_ARN" != "None" ]]; then
    ok "WAF WebACL associated with ALB"
  else
    warn "No WAF WebACL associated — expected for prod"
  fi
else
  warn "No ALB found matching cluster name — WAF check skipped"
fi

echo ""
echo "--- VPC Flow Logs ---"
VPC_ID=$(aws eks describe-cluster \
  --name "$CLUSTER_NAME" \
  --region "$AWS_REGION" \
  --query 'cluster.resourcesVpcConfig.vpcId' \
  --output text 2>/dev/null)

if [[ -n "$VPC_ID" ]]; then
  FL_COUNT=$(aws ec2 describe-flow-logs \
    --filter "Name=resource-id,Values=$VPC_ID" \
    --query 'length(FlowLogs)' \
    --output text --region "$AWS_REGION" 2>/dev/null || echo "0")
  if [[ "$FL_COUNT" -gt 0 ]]; then
    ok "VPC flow logs enabled ($FL_COUNT log(s)) for $VPC_ID"
  else
    fail "VPC flow logs NOT enabled for $VPC_ID"
  fi
fi

echo ""
echo "========================================================"
if [[ "$FAIL" -eq 0 ]]; then
  echo -e "${GREEN}All checks passed.${NC}"
else
  echo -e "${RED}One or more checks failed. Review output above.${NC}"
  exit 1
fi
echo "========================================================"
