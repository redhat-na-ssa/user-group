"""Guestbook - demo 5 edition: the demo 1 guestbook, plus what secret
management changes, visible on every page.

What it shows on every page:
  * APP_ENV, APP_COLOR - environment name and banner colour (ConfigMap: not secret)
  * pod name           - which replica answered
  * DB user            - the PostgreSQL login this request used (session_user);
                         with Vault's database engine it changes on every rotation
  * API key, twice     - the same Secret key read two ways:
                           env var API_KEY  - read once, when the pod started
                           file             - read now, on every request
                         after a rotation the file changes within a minute or
                         so, the env var only when the pod restarts (Reloader)
  * TLS certificate    - expiry of the mounted certificate, if there is one

Credentials are read from files on every connection (DB_SECRET_DIR), so a
rotated password is picked up without a restart. When the files are missing
the env vars POSTGRESQL_USER / POSTGRESQL_PASSWORD are used (demo 1 style).
"""
import os
import socket
import ssl
from datetime import datetime, timezone
from pathlib import Path

import psycopg
from flask import Flask, redirect, render_template, request, url_for

VERSION = "5.0"

DB_SECRET_DIR = Path(os.getenv("DB_SECRET_DIR", "/var/run/secrets/db"))
API_SECRET_FILE = Path(os.getenv("API_SECRET_FILE", "/var/run/secrets/api/api-key"))
TLS_CERT_FILE = Path(os.getenv("TLS_CERT_FILE", "/var/run/secrets/tls/tls.crt"))
API_KEY_AT_START = os.getenv("API_KEY", "")   # env vars never change in a running pod

app = Flask(__name__)


def read(path: Path) -> str:
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def db_login():
    """(user, password, source) - the files first, read on every call."""
    user, password = read(DB_SECRET_DIR / "username"), read(DB_SECRET_DIR / "password")
    if user and password:
        return user, password, f"file {DB_SECRET_DIR}"
    return (os.getenv("POSTGRESQL_USER", "guestbook"),
            os.getenv("POSTGRESQL_PASSWORD", ""), "env vars")


def db():
    user, password, _ = db_login()
    return psycopg.connect(
        host=os.getenv("DB_HOST", "postgresql"),
        port=os.getenv("DB_PORT", "5432"),
        dbname=os.getenv("POSTGRESQL_DATABASE", "guestbook"),
        user=user, password=password, connect_timeout=3, autocommit=True)


def mask(value: str) -> str:
    if not value:
        return "(not set)"
    return "*" * max(len(value) - 4, 3) + value[-4:]


def cert_expiry():
    """notAfter of the mounted certificate, or None."""
    if not TLS_CERT_FILE.exists():
        return None
    try:
        info = ssl._ssl._test_decode_cert(str(TLS_CERT_FILE))  # stdlib, no extra package
        end = datetime.strptime(info["notAfter"], "%b %d %H:%M:%S %Y %Z").replace(tzinfo=timezone.utc)
        left = int((end - datetime.now(timezone.utc)).total_seconds() // 60)
        return f"{end:%H:%M:%S} UTC ({left} min left), issuer {dict(x[0] for x in info['issuer']).get('commonName', '?')}"
    except Exception as exc:  # it's a demo: show it, don't fail
        return f"unreadable: {exc}"


def init_db(conn):
    conn.execute(
        """CREATE TABLE IF NOT EXISTS entries (
               id      SERIAL PRIMARY KEY,
               name    TEXT NOT NULL,
               message TEXT NOT NULL,
               pod     TEXT NOT NULL,
               version TEXT NOT NULL,
               created TIMESTAMPTZ NOT NULL DEFAULT now())""")


@app.route("/")
def index():
    entries, error, session_user = [], None, None
    try:
        with db() as conn:
            init_db(conn)
            session_user = conn.execute("SELECT session_user").fetchone()[0]
            entries = conn.execute(
                "SELECT name, message, pod, version, created "
                "FROM entries ORDER BY created DESC LIMIT 50").fetchall()
    except Exception as exc:  # show the failure instead of a 500 - it's a demo
        error = str(exc)
    return render_template(
        "index.html",
        version=VERSION,
        pod=socket.gethostname(),
        env=os.getenv("APP_ENV", "unknown"),
        color=os.getenv("APP_COLOR", "#cc0000"),
        title=os.getenv("APP_TITLE", "OpenShift Guestbook"),
        db_host=os.getenv("DB_HOST", "postgresql"),
        db_user=session_user,
        db_source=db_login()[2],
        api_env=mask(API_KEY_AT_START),
        api_file=mask(read(API_SECRET_FILE)),
        cert=cert_expiry(),
        entries=entries,
        error=error,
    )


@app.post("/sign")
def sign():
    name = request.form.get("name", "").strip()[:60] or "anonymous"
    message = request.form.get("message", "").strip()[:280]
    if message:
        with db() as conn:
            conn.execute(
                "INSERT INTO entries (name, message, pod, version) VALUES (%s, %s, %s, %s)",
                (name, message, socket.gethostname(), VERSION))
    return redirect(url_for("index"))


@app.route("/healthz")
def healthz():
    """Liveness: the process is up."""
    return {"status": "ok", "version": VERSION, "pod": socket.gethostname()}


@app.route("/readyz")
def readyz():
    """Readiness: only take traffic when the database is reachable."""
    try:
        with db() as conn:
            conn.execute("SELECT 1")
        return {"status": "ready"}
    except Exception as exc:
        return {"status": "not ready", "error": str(exc)}, 503


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
