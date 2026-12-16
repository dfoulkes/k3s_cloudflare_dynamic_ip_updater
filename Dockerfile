# Debian 13 (trixie). The tag is named so a base-image change is a reviewed diff.
FROM python:3.11-slim-trixie
# The base tag lags Debian security updates; take them at build time.
RUN export DEBIAN_FRONTEND=noninteractive \
 && apt-get update \
 && apt-get upgrade -y --no-install-recommends \
 && rm -rf /var/lib/apt/lists/*
COPY ./dist/cloudflareupdateip-0.1.0-py3-none-any.whl /tmp/dist/cloudflareupdateip-0.1.0-py3-none-any.whl
# Runtime deps (cloudflare -> requests -> certifi, urllib3) resolve fresh here,
# so certifi's CA bundle is current on every rebuild.
# pip, setuptools and wheel are install-time tools that nothing uses at runtime, and they
# carry HIGH CVEs (setuptools and its vendored jaraco.context, wheel, and the setuptools
# 70.3.0 that pip vendors as pkg_resources): remove them once the app is in (OPS-203).
RUN pip install --no-cache-dir --upgrade pip \
 && pip install --no-cache-dir /tmp/dist/cloudflareupdateip-0.1.0-py3-none-any.whl \
 && pip uninstall -y setuptools wheel \
 && python -m pip uninstall -y pip \
 && rm -rf /tmp/dist
CMD ["cfcli", "update"]
