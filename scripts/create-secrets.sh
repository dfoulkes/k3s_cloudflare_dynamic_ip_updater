#!/usr/bin/env bash
# Builds the two Secrets the CronJob reads, in namespace cloudflare-ddns, from
# Infisical. CI never creates them: run this by hand once, and after a rotation.
#
#   scripts/create-secrets.sh            # check both values exist in Infisical
#   scripts/create-secrets.sh --apply    # create/update the Secrets
#
# Source: Infisical project homelab, env prod, path /:
#   ${CF_TOKEN_KEY}   -> cf-secret/cf-token          (Cloudflare API token, DNS edit)
#   ${DOMAIN_KEY}     -> website-domain-secret/website-domain
# Needs kubectl (admin), curl, jq and a token in $INFISICAL_TOKEN or
# ~/.config/infisical/token. Never prints a secret value.
set -euo pipefail

INFISICAL_URL="${INFISICAL_URL:-https://infisical.foulkes.cloud}"
WORKSPACE_ID="${INFISICAL_WORKSPACE_ID:-5c533f1a-81e8-41a2-b6f1-395887dfc391}"
NAMESPACE="${NAMESPACE:-cloudflare-ddns}"
CF_TOKEN_KEY="${CF_TOKEN_KEY:-CLOUDFLARE_DDNS_TOKEN}"
DOMAIN_KEY="${DOMAIN_KEY:-CLOUDFLARE_DDNS_DOMAIN}"
TOKEN="${INFISICAL_TOKEN:-$(cat "${HOME}/.config/infisical/token")}"
apply=false
[ "${1:-}" = "--apply" ] && apply=true

fetch() {
  curl -sf -H "Authorization: Bearer ${TOKEN}" \
    "${INFISICAL_URL}/api/v3/secrets/raw/$1?workspaceId=${WORKSPACE_ID}&environment=prod&secretPath=/" \
    | jq -er '.secret.secretValue' 2>/dev/null \
    || { echo "error: could not read $1 from Infisical" >&2; exit 1; }
}

cf_token="$(fetch "$CF_TOKEN_KEY")"
domain="$(fetch "$DOMAIN_KEY")"
[ -n "$cf_token" ] && [ -n "$domain" ] || { echo "error: empty value from Infisical" >&2; exit 1; }
echo "Infisical: $CF_TOKEN_KEY and $DOMAIN_KEY present."
$apply || { echo "Check only. Re-run with --apply to write the Secrets."; exit 0; }

# Values go to kubectl on stdin, never on a command line.
put() { # name key value
  printf '%s=%s\n' "$2" "$3" \
    | kubectl create secret generic "$1" -n "$NAMESPACE" --from-env-file=/dev/stdin --dry-run=client -o yaml \
    | kubectl label --local -f - -o yaml app.kubernetes.io/managed-by=create-secrets.sh service=cloudflare-ddns \
    | kubectl apply -f - >/dev/null
  echo "Secret $NAMESPACE/$1 applied (key: $2)."
}
put cf-secret cf-token "$cf_token"
put website-domain-secret website-domain "$domain"
