#!/usr/bin/env bash
# Builds the Secret the CronJob reads (cf-secret, key cf-token) in namespace
# cloudflare-ddns from Infisical. CI never creates it: run this by hand once,
# and after a rotation. The domain is plain config in k8s/scheduler.yaml.
#
#   scripts/create-secrets.sh            # check the value exists in Infisical
#   scripts/create-secrets.sh --apply    # create/update the Secret
#
# Source: Infisical project homelab, env prod, path /, key CLOUDFLARE_DDNS_TOKEN
# (Cloudflare API token with DNS edit on foulkes.cloud).
# Needs kubectl (admin), curl, jq and a token in $INFISICAL_TOKEN or
# ~/.config/infisical/token. Never prints a secret value.
set -euo pipefail

INFISICAL_URL="${INFISICAL_URL:-https://infisical.foulkes.cloud}"
WORKSPACE_ID="${INFISICAL_WORKSPACE_ID:-5c533f1a-81e8-41a2-b6f1-395887dfc391}"
NAMESPACE="${NAMESPACE:-cloudflare-ddns}"
CF_TOKEN_KEY="${CF_TOKEN_KEY:-CLOUDFLARE_DDNS_TOKEN}"
TOKEN="${INFISICAL_TOKEN:-$(cat "${HOME}/.config/infisical/token")}"
apply=false
[ "${1:-}" = "--apply" ] && apply=true

cf_token="$(curl -sf -H "Authorization: Bearer ${TOKEN}" \
  "${INFISICAL_URL}/api/v3/secrets/raw/${CF_TOKEN_KEY}?workspaceId=${WORKSPACE_ID}&environment=prod&secretPath=/" \
  | jq -er '.secret.secretValue' 2>/dev/null)" \
  || { echo "error: could not read ${CF_TOKEN_KEY} from Infisical" >&2; exit 1; }
[ -n "$cf_token" ] || { echo "error: ${CF_TOKEN_KEY} is empty in Infisical" >&2; exit 1; }
echo "Infisical: ${CF_TOKEN_KEY} present."
$apply || { echo "Check only. Re-run with --apply to write the Secret."; exit 0; }

# The value goes to kubectl on stdin, never on a command line.
printf 'cf-token=%s\n' "$cf_token" \
  | kubectl create secret generic cf-secret -n "$NAMESPACE" --from-env-file=/dev/stdin --dry-run=client -o yaml \
  | kubectl label --local -f - -o yaml app.kubernetes.io/managed-by=create-secrets.sh service=cloudflare-ddns \
  | kubectl apply -f - >/dev/null
echo "Secret ${NAMESPACE}/cf-secret applied (key: cf-token)."
