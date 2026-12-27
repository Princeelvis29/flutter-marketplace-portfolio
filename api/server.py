"""Loopback-only, fictional-service REST API. No external integrations."""
import json
import secrets
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit, parse_qs

class ApiError(Exception):
    def __init__(self, status, message):
        super().__init__(message)
        self.status = status
        self.message = message

class Marketplace:
    def __init__(self):
        self.lock = threading.RLock()
        self.users = {
            "customer@example.test": {"id": 1, "name": "Demo Customer", "role": "customer"},
            "provider@example.test": {"id": 2, "name": "Demo Provider", "role": "provider"},
            "provider2@example.test": {"id": 3, "name": "Demo Provider 2", "role": "provider"},
        }
        self.services = [
            {"id": 1, "title": "Home electrical inspection", "category": "Home care", "provider": "Northline Electrical", "provider_id": 2, "price_minor": 450000, "description": "Fictional 45-minute inspection and checklist."},
            {"id": 2, "title": "Laptop diagnostics", "category": "Technology", "provider": "Northline Electrical", "provider_id": 2, "price_minor": 350000, "description": "Fictional hardware and software assessment."},
            {"id": 3, "title": "Office deep cleaning", "category": "Home care", "provider": "Clearview Services", "provider_id": 3, "price_minor": 1200000, "description": "Fictional scheduled cleaning for a small office."},
            {"id": 4, "title": "Business brand consultation", "category": "Professional", "provider": "Clearview Services", "provider_id": 3, "price_minor": 700000, "description": "Fictional 60-minute introductory session."},
            {"id": 5, "title": "Wi-Fi setup consultation", "category": "Technology", "provider": "Northline Electrical", "provider_id": 2, "price_minor": 500000, "description": "Fictional network coverage and setup advice."},
        ]
        self.tokens = {}
        self.bookings = []
        self.next_id = 1

    def auth(self, header):
        user = self.tokens.get(header.removeprefix("Bearer ")) if header.startswith("Bearer ") else None
        if not user:
            raise ApiError(401, "Sign in to continue.")
        return user

    def dispatch(self, method, path, headers, body):
        url = urlsplit(path)
        with self.lock:
            if method == "POST" and url.path == "/auth/login":
                email = body.get("email")
                user = self.users.get(email) if isinstance(email, str) else None
                if not user or body.get("password") != "LocalDemoOnly!2026":
                    raise ApiError(401, "Invalid demo credentials.")
                if len(self.tokens) >= 500:
                    raise ApiError(429, "Restart the local lab to clear demo sessions.")
                token = secrets.token_urlsafe(32)
                self.tokens[token] = user
                return 200, {"token": token, "user": user}
            user = self.auth(headers.get("Authorization", ""))
            if method == "POST" and url.path == "/auth/logout":
                self.tokens.pop(headers["Authorization"].removeprefix("Bearer "), None)
                return 200, {"ok": True}
            if method == "GET" and url.path == "/services":
                query = parse_qs(url.query)
                term = query.get("q", [""])[0].lower()[:100]
                category = query.get("category", [""])[0]
                return 200, {"services": [s for s in self.services if (not category or s["category"] == category) and (not term or term in (s["title"]+" "+s["description"]+" "+s["provider"]).lower())]}
            if method == "GET" and url.path == "/bookings":
                key = "customer_id" if user["role"] == "customer" else "provider_id"
                return 200, {"bookings": [b.copy() for b in self.bookings if b[key] == user["id"]]}
            if method == "POST" and url.path == "/bookings":
                if user["role"] != "customer":
                    raise ApiError(403, "Only customers can request services.")
                service_id = body.get("service_id")
                service = next((s for s in self.services if type(service_id) is int and s["id"] == service_id), None)
                if not service:
                    raise ApiError(422, "Select a valid service.")
                if any(b["customer_id"]==user["id"] and b["service_id"]==service_id and b["status"] in ("requested","accepted") for b in self.bookings):
                    raise ApiError(409, "An active request already exists for this service.")
                if len(self.bookings) >= 1000:
                    raise ApiError(429, "Lab capacity reached.")
                booking = {"id": self.next_id, "service_id": service["id"], "title": service["title"], "customer_id": user["id"], "provider_id": service["provider_id"], "price_minor": service["price_minor"], "status": "requested"}
                self.next_id += 1
                self.bookings.append(booking)
                return 201, {"booking": booking.copy()}
            if method == "PATCH" and url.path.startswith("/bookings/"):
                if user["role"] != "provider":
                    raise ApiError(403, "Only providers can update assigned requests.")
                try:
                    booking_id = int(url.path.rsplit("/", 1)[1])
                except ValueError:
                    raise ApiError(404, "Request not found.")
                booking = next((b for b in self.bookings if b["id"] == booking_id and b["provider_id"] == user["id"]), None)
                if not booking:
                    raise ApiError(404, "Request not found.")
                allowed = {"requested": ("accepted", "declined"), "accepted": ("completed",)}
                status = body.get("status")
                if status not in allowed.get(booking["status"], ()):
                    raise ApiError(409, "Invalid status transition.")
                booking["status"] = status
                return 200, {"booking": booking.copy()}
            raise ApiError(404, "Endpoint not found.")

def handler_for(app):
    class Handler(BaseHTTPRequestHandler):
        def origin_allowed(self):
            origin = self.headers.get("Origin")
            if not origin:
                return True
            try:
                parsed = urlsplit(origin)
                return parsed.scheme == "http" and parsed.hostname in ("localhost","127.0.0.1") and parsed.username is None and parsed.password is None and parsed.path == "" and not parsed.query and not parsed.fragment
            except ValueError:
                return False
        def local_host(self):
            host = self.headers.get("Host","")
            return host in ("localhost", "127.0.0.1", f"localhost:{self.server.server_port}", f"127.0.0.1:{self.server.server_port}")
        def respond(self, code, data):
            raw = json.dumps(data).encode()
            self.send_response(code)
            if self.headers.get("Origin") and self.origin_allowed():
                self.send_header("Access-Control-Allow-Origin", self.headers["Origin"])
                self.send_header("Vary", "Origin")
                self.send_header("Access-Control-Allow-Methods", "GET, POST, PATCH, OPTIONS")
                self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(raw)
        def process(self):
            try:
                if not self.local_host() or not self.origin_allowed():
                    raise ApiError(403, "Loopback origins only.")
                if self.command == "OPTIONS":
                    return self.respond(200, {})
                body = {}
                if self.command in ("POST","PATCH"):
                    try:
                        length = int(self.headers.get("Content-Length", "0"))
                        if not 0 <= length <= 8192:
                            raise ApiError(413, "Payload too large.")
                        if length:
                            body = json.loads(self.rfile.read(length))
                            if not isinstance(body, dict):
                                raise ValueError("Object expected.")
                    except (ValueError, UnicodeDecodeError):
                        raise ApiError(400, "Invalid JSON.")
                code, result = app.dispatch(self.command, self.path, self.headers, body)
                self.respond(code, result)
            except ApiError as error:
                self.respond(error.status, {"error": error.message})
        do_GET = do_POST = do_PATCH = do_OPTIONS = process
    return Handler

if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", 8765), handler_for(Marketplace()))
    print("Fictional marketplace API: http://127.0.0.1:8765", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
