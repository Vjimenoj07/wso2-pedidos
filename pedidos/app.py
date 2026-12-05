"""Servicio Pedidos: recibe solicitudes y decide su aceptacion.
Consulta Catalogo directamente e Inventario a traves de WSO2 MI."""
import json, os, re, sqlite3, urllib.error, urllib.request, uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("PORT", "8080"))
DB_PATH = os.environ.get("DB_PATH", "/data/pedidos.db")
CATALOGO_URL = os.environ.get("CATALOGO_URL", "http://catalogo:8082")
MI_URL = os.environ.get("MI_URL", "http://mi:8290/inventario")
CATALOGO_TIMEOUT = float(os.environ.get("CATALOGO_TIMEOUT", "2"))
INVENTARIO_TIMEOUT = float(os.environ.get("INVENTARIO_TIMEOUT", "5"))
SKU_RE = re.compile(r"^[A-Z]{3}-[0-9]{3}$")


class Upstream(Exception):
    def __init__(self, status, code, message):
        self.status, self.code, self.message = status, code, message


def db():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db():
    os.makedirs(os.path.dirname(DB_PATH), exist_ok=True)
    with db() as c:
        c.execute("""CREATE TABLE IF NOT EXISTS orders (id INTEGER PRIMARY KEY AUTOINCREMENT,
                     sku TEXT, quantity INTEGER, status TEXT, total REAL, correlation_id TEXT)""")


def call_json(url, timeout, corr, name):
    req = urllib.request.Request(url, headers={"X-Correlation-ID": corr, "Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        try:
            err = json.loads(e.read()).get("error", {})
        except Exception:
            err = {}
        raise Upstream(e.code, err.get("code", "UPSTREAM_ERROR"), err.get("message", f"{name} devolvio {e.code}"))
    except Exception as e:  # timeout, conexion rechazada, etc.
        raise Upstream(503, "UPSTREAM_UNAVAILABLE", f"{name} no disponible: {type(e).__name__}")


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
        m = re.fullmatch(r"/orders/(\d+)", self.path)
        if m:
            with db() as c:
                row = c.execute("SELECT * FROM orders WHERE id=?", (m.group(1),)).fetchone()
            if row is None:
                return self._error(404, "ORDER_NOT_FOUND", "Pedido inexistente", corr)
            return self._json(200, dict(row), corr)
        self._error(404, "NOT_FOUND", "Recurso inexistente", corr)

    def do_POST(self):
        corr = self.headers.get("X-Correlation-ID") or str(uuid.uuid4())
        if self.path != "/orders":
            return self._error(404, "NOT_FOUND", "Recurso inexistente", corr)
        try:
            body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", "0"))))
            sku, qty = body["sku"], int(body["quantity"])
            if not isinstance(sku, str) or not SKU_RE.match(sku) or qty <= 0:
                raise ValueError
        except Exception:
            print(f"[pedidos] corr={corr} solicitud mal formada", flush=True)
            return self._error(400, "BAD_REQUEST", "Se espera {\"sku\":\"AAA-000\",\"quantity\":n>0}", corr)
        try:
            product = call_json(f"{CATALOGO_URL}/products/{sku}", CATALOGO_TIMEOUT, corr, "Catalogo")
            stock = call_json(f"{MI_URL}/stock/{sku}", INVENTARIO_TIMEOUT, corr, "Inventario")
        except Upstream as e:
            print(f"[pedidos] corr={corr} sku={sku} fallo: {e.code}", flush=True)
            status = 404 if e.code == "PRODUCT_NOT_FOUND" else 503
            return self._error(status, e.code, e.message, corr)
        accepted = stock["quantity"] >= qty
        total = round(product["price"] * qty, 2) if accepted else 0.0
        status_txt = "ACCEPTED" if accepted else "REJECTED_NO_STOCK"
        with db() as c:
            cur = c.execute("INSERT INTO orders (sku,quantity,status,total,correlation_id) VALUES (?,?,?,?,?)",
                            (sku, qty, status_txt, total, corr))
            oid = cur.lastrowid
        print(f"[pedidos] corr={corr} order={oid} sku={sku} qty={qty} -> {status_txt}", flush=True)
        self._json(201 if accepted else 409,
                   {"id": oid, "sku": sku, "quantity": qty, "status": status_txt, "total": total,
                    "stockSeen": stock["quantity"], "correlationId": corr}, corr)


if __name__ == "__main__":
    init_db()
    print(f"[pedidos] escuchando en :{PORT}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
