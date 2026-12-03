from flask import Flask, jsonify, send_from_directory

from config import AWS_ACCESS_KEY_ID

app = Flask(__name__, static_folder="static")

ITEMS = [{"id": 1, "name": "SBOM"}, {"id": 2, "name": "Cosign"}, {"id": 3, "name": "Kyverno"}]


@app.get("/")
def index():
    return send_from_directory(app.static_folder, "index.html")


@app.get("/api/health")
def health():
    return jsonify(status="ok")


@app.get("/api/items")
def items():
    return jsonify(items=ITEMS, storage_key_configured=bool(AWS_ACCESS_KEY_ID))
