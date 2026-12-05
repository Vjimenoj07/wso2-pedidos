"""Simulador de sistema heredado: servicio SOAP 1.1 / XML de inventario.
Solo biblioteca estandar. Almacenamiento propio en SQLite."""
import json, os, sqlite3, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import xml.etree.ElementTree as ET

PORT = int(os.environ.get("PORT", "8081"))
DB_PATH = os.environ.get("DB_PATH", "/data/inventario.db")
VERSION = os.environ.get("INVENTARIO_VERSION", "1")
WSDL_PATH = os.environ.get("WSDL_PATH", "/app/inventario.wsdl")
NS_ENV = "http://schemas.xmlsoap.org/soap/envelope/"
NS_INV = "http://aos.unex.es/inventario"
CONFIG = {"delay_ms": int(os.environ.get("DELAY_MS", "0"))}
LOCK = threading.Lock()


def db():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db():
    os.makedirs(os.path.dirname(DB_PATH), exist_ok=True)
    with db() as c:
        c.execute("CREATE TABLE IF NOT EXISTS stock (sku TEXT PRIMARY KEY, quantity INTEGER, warehouse TEXT)")
        if c.execute("SELECT COUNT(*) FROM stock").fetchone()[0] == 0:
            c.executemany("INSERT INTO stock VALUES (?,?,?)", [
                ("MON-001", 15, "A1"), ("TEC-002", 0, "B2"),
                ("RAT-003", 42, "A3"), ("CAB-004", 7, "C1")])


def envelope(body_xml):
    return ('<?xml version="1.0" encoding="UTF-8"?>'
            f'<soapenv:Envelope xmlns:soapenv="{NS_ENV}" xmlns:inv="{NS_INV}">'
            f'<soapenv:Body>{body_xml}</soapenv:Body></soapenv:Envelope>')


def fault(code, text):
    return envelope(f"<soapenv:Fault><faultcode>soapenv:{code}</faultcode><faultstring>{text}</faultstring></soapenv:Fault>")


class Handler(BaseHTTPRequestHandler):
    server_version = "InventarioSOAP/" + VERSION

    def log_message(self, fmt, *args):
        pass

    def _send(self, status, body, ctype="text/xml; charset=utf-8", corr=""):
        data = body.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("X-Inventario-Version", VERSION)
        if corr:
            self.send_header("X-Correlation-ID", corr)
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path.startswith("/health"):
            return self._send(200, '{"status":"UP"}', "application/json")
        if self.path.startswith("/inventory") and "wsdl" in self.path.lower():
            with open(WSDL_PATH, encoding="utf-8") as f:
                return self._send(200, f.read())
        self._send(404, fault("Client", "NOT_FOUND"))

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length)
        if self.path.startswith("/admin/config"):
            try:
                CONFIG["delay_ms"] = int(json.loads(raw)["delay_ms"])
            except Exception:
                return self._send(400, '{"error":"bad config"}', "application/json")
            return self._send(200, json.dumps(CONFIG), "application/json")
        if not self.path.startswith("/inventory"):
            return self._send(404, fault("Client", "NOT_FOUND"))

        corr = self.headers.get("X-Correlation-ID", "")
        if CONFIG["delay_ms"] > 0:
            time.sleep(CONFIG["delay_ms"] / 1000.0)
        try:
            root = ET.fromstring(raw)
            req = root.find(f"{{{NS_ENV}}}Body/{{{NS_INV}}}GetStockRequest")
            sku = req.find(f"{{{NS_INV}}}sku").text.strip()
        except Exception:
            print(f"[inventario] corr={corr} MALFORMED_REQUEST", flush=True)
            return self._send(500, fault("Client", "MALFORMED_REQUEST"), corr=corr)

        with LOCK, db() as c:
            row = c.execute("SELECT * FROM stock WHERE sku=?", (sku,)).fetchone()
        if row is None:
            print(f"[inventario] corr={corr} sku={sku} PRODUCT_NOT_FOUND", flush=True)
            return self._send(500, fault("Client", "PRODUCT_NOT_FOUND"), corr=corr)
        print(f"[inventario] corr={corr} sku={sku} quantity={row['quantity']}", flush=True)
        body = (f"<inv:GetStockResponse><inv:sku>{row['sku']}</inv:sku>"
                f"<inv:quantity>{row['quantity']}</inv:quantity>"
                f"<inv:warehouse>{row['warehouse']}</inv:warehouse></inv:GetStockResponse>")
        self._send(200, envelope(body), corr=corr)


if __name__ == "__main__":
    init_db()
    print(f"[inventario] v{VERSION} escuchando en :{PORT}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
