"""Servicio Catalogo: API REST/JSON con almacenamiento propio (SQLite)."""
import json, os, re, sqlite3, uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("PORT", "8082"))
DB_PATH = os.environ.get("DB_PATH", "/data/catalogo.db")


def db():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db():
    os.makedirs(os.path.dirname(DB_PATH), exist_ok=True)
    with db() as c:
        c.execute("CREATE TABLE IF NOT EXISTS products (sku TEXT PRIMARY KEY, name TEXT, price REAL)")
        if c.execute("SELECT COUNT(*) FROM products").fetchone()[0] == 0:
            c.executemany("INSERT INTO products VALUES (?,?,?)", [
                ("MON-001", "Monitor 24 pulgadas", 129.90), ("TEC-002", "Teclado mecanico", 59.50),
                ("RAT-003", "Raton inalambrico", 24.00), ("CAB-004", "Cable HDMI 2 m", 9.95)])


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def _json(self, status, obj, corr):
        data = json.dumps(obj).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("X-Correlation-ID", corr)
        self.end_headers()
        self.wfile.write(data)

    def _error(self, status, code, message, corr):
        self._json(status, {"error": {"code": code, "message": message, "correlationId": corr}}, corr)

    def do_GET(self):
        corr = self.headers.get("X-Correlation-ID") or str(uuid.uuid4())
        if self.path == "/health":
            return self._json(200, {"status": "UP"}, corr)
        if self.path == "/products":
            with db() as c:
                rows = [dict(r) for r in c.execute("SELECT * FROM products")]
            print(f"[catalogo] corr={corr} GET /products", flush=True)
            return self._json(200, rows, corr)
        m = re.fullmatch(r"/products/([^/]+)", self.path)
        if m:
            with db() as c:
                row = c.execute("SELECT * FROM products WHERE sku=?", (m.group(1),)).fetchone()
            print(f"[catalogo] corr={corr} GET {self.path} -> {'200' if row else '404'}", flush=True)
            if row is None:
                return self._error(404, "PRODUCT_NOT_FOUND", f"Producto {m.group(1)} inexistente", corr)
            return self._json(200, dict(row), corr)
        self._error(404, "NOT_FOUND", "Recurso inexistente", corr)


if __name__ == "__main__":
    init_db()
    print(f"[catalogo] escuchando en :{PORT}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
