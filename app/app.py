import os

from flask import Flask, jsonify, send_from_directory

app = Flask(__name__, static_folder="static")

# Injected at runtime from the Kubernetes Secret (decrypted from SOPS), never stored in the code.
STORAGE_API_KEY = os.environ.get("STORAGE_API_KEY", "")

ITEMS = [{"id": 1, "name": "SBOM"}, {"id": 2, "name": "Cosign"}, {"id": 3, "name": "Kyverno"}]


@app.get("/")
def index():
    return send_from_directory(app.static_folder, "index.html")


@app.get("/api/health")
def health():
    return jsonify(status="ok")


@app.get("/api/items")
def items():
    return jsonify(items=ITEMS, storage_key_configured=bool(STORAGE_API_KEY))
