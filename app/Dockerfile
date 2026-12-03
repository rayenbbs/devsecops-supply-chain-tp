# shortcut: base image pinned by version only; pin it by digest (python:3.13-slim@sha256:...) for a fully immutable build.
FROM python:3.13-slim

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app

# Debian security updates that are newer than the base image.
RUN apt-get update && apt-get upgrade -y --no-install-recommends && rm -rf /var/lib/apt/lists/*

# pip and setuptools are only needed to install: removing them drops their bundled libraries (and their CVEs).
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt && pip uninstall -y pip setuptools

COPY app.py .
COPY static ./static

# Numeric UID so that Kubernetes can check runAsNonRoot.
USER 10001:10001
EXPOSE 8080

# /tmp is the only writable path (emptyDir in the pod, readOnlyRootFilesystem everywhere else).
CMD ["gunicorn", "-b", "0.0.0.0:8080", "--worker-tmp-dir", "/tmp", "app:app"]
