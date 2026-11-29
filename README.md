# Overview

Although my home IP is relatively static with my current ISP it is still consumer grade internet and
thus subject to change. I have a few services that I would like to access from outside my home network, the main one 
being the link between Cloudflare and my home network for my blog.

So to avoid possible outages on my blog I have created a script that will update the Cloudflare DNS record with my current
home IP address.

This works as follows:
1. Get the current public IP address of the home network
2. Get the current IP address of the DNS record in Cloudflare
3. If the IP addresses are different, update the DNS record with the new IP address

---

# Requirements

- Python 3.11+
- Cloudflare API Token

---

# Deployment (OPS-149)

Deployed from `main` by `.github/workflows/publish-docker.yaml`:

1. **publish** (GitHub-hosted) runs the tests and pylint, builds `linux/amd64,linux/arm64`, and pushes
   `ghcr.io/dfoulkes/k3s_cloudflare_dynamic_ip_updater` tagged `:v<release>`, `:sha-<commit>` and `:latest`.
2. **deploy** (self-hosted runner `cloudflare-ddns-runner-1`, environment `production`) applies
   `k8s/scheduler.yaml` into namespace **`cloudflare-ddns`**, with the image **pinned to the digest just pushed**.
   It then runs the CronJob once (`kubectl create job --from=cronjob/...`) and fails unless that run completes.

`drift-check.yml` runs daily. It fails if the live CronJob differs from `main` or isn't pinned to a digest.

## First deploy (once, admin)

1. `kubectl apply -f k8s/namespace.yaml`, then apply dfoulkes/k3s-cluster `ci_identity.yml` (it grants CI this
   namespace only).
2. `scripts/create-secrets.sh`, then `scripts/create-secrets.sh --apply`. This builds `cf-secret` in `cloudflare-ddns`
   from Infisical `CLOUDFLARE_DDNS_TOKEN`. CI never creates Secrets; re-run it after a rotation. The domain
   (`CURRENT_DOMAIN=foulkes.cloud`) is plain config in `k8s/scheduler.yaml`.
3. Merge to `main` or run the workflow by hand. When the new CronJob's first run has succeeded, delete the old one:
   `kubectl -n default delete cronjob cloudflare-ip-updater` (plus `cf-secret` and `website-domain-secret` in `default`).

## Rollback

Re-run an earlier successful **Build, publish and deploy** run (it re-applies that run's digest). Or apply
`k8s/scheduler.yaml` with `image:` set to a previous `@sha256:` digest from the package's history.

