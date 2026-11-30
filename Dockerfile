FROM python:3.12-slim-trixie@sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016 AS runtime

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get -y upgrade \
    && rm -rf /var/lib/apt/lists/*

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

RUN addgroup --system --gid 10001 rommates \
    && adduser --system --uid 10001 --ingroup rommates --home /app rommates

WORKDIR /app
COPY requirements.txt ./
RUN python -m pip install --no-cache-dir --upgrade pip==26.3 \
    && python -m pip install --no-cache-dir -r requirements.txt

COPY app ./app
# World-readable so the image still works when compose overrides the runtime user with
# PUID/PGID (an arbitrary uid with no entry in /etc/passwd). /data and /emulation are
# bind mounts in practice, so their ownership comes from the host, not from here.
RUN mkdir -p /data /emulation /snapshots \
    && chown -R rommates:rommates /app /data /emulation /snapshots \
    && chmod -R a+rX /app

# Default for a bare `docker run`. compose.yaml overrides this with PUID/PGID so the
# container writes ROM files as the account that owns the Emulation directory.
USER rommates
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/api/health', timeout=3)" || exit 1

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080", "--workers", "1", "--proxy-headers"]
