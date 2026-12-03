#!/usr/bin/env bash
# Bonus: sends the JSON reports of a CI run to DefectDojo (/api/v2/import-scan/).
# Usage: DD_URL=http://localhost:8080 DD_TOKEN=<api v2 key> scripts/defectdojo-import.sh <run id>
# DefectDojo itself: git clone https://github.com/DefectDojo/django-DefectDojo && docker compose up -d
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
: "${DD_URL:?}" "${DD_TOKEN:?}"
RUN_ID="${1:?GitHub Actions run id (gh run list)}"

rm -rf reports && gh run download "$RUN_ID" --dir reports

import() { # $1 = file, $2 = DefectDojo parser name
  [ -f "$1" ] || { echo "skip $1"; return; }
  curl -sSf -X POST "$DD_URL/api/v2/import-scan/" \
    -H "Authorization: Token $DD_TOKEN" \
    -F "scan_type=$2" -F "file=@$1" \
    -F "product_type_name=TP DevSecOps" -F "product_name=devsecops-tp-app" \
    -F "engagement_name=CI run $RUN_ID" -F "auto_create_context=true" \
    -F "deduplication_on_engagement=false" -F "close_old_findings=true" > /dev/null
  echo "imported $1 as $2"
}

import reports/report-gitleaks/gitleaks.json "Gitleaks Scan"
import reports/report-iac/trivy-iac.json "Trivy Scan"
import reports/report-sast-sca/bandit.json "Bandit Scan"
import reports/report-sast-sca/trivy-sca.json "Trivy Scan"
import reports/report-image-sbom/trivy-image.json "Trivy Scan"
