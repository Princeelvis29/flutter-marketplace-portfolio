import json
import threading
import unittest
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from http.server import ThreadingHTTPServer
from server import Marketplace, handler_for

class MarketplaceTests(unittest.TestCase):
    def setUp(self):
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), handler_for(Marketplace()))
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.base = f"http://127.0.0.1:{self.server.server_port}"
    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()
    def call(self, path, method="GET", data=None, token=None, extra=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer "+token
        headers.update(extra or {})
        req = Request(self.base+path, method=method, headers=headers, data=json.dumps(data).encode() if data is not None else None)
        try:
            with urlopen(req, timeout=5) as result:
                return result.status, json.load(result)
        except HTTPError as error:
            return error.code, json.load(error)
    def login(self, role):
        code, result = self.call("/auth/login","POST",{"email":role+"@example.test","password":"LocalDemoOnly!2026"})
        self.assertEqual(code,200)
        return result["token"]
    def test_01_auth_required_and_invalid(self):
        self.assertEqual(self.call("/services")[0],401)
        self.assertEqual(self.call("/auth/login","POST",{"email":"customer@example.test","password":"bad"})[0],401)
    def test_02_search_and_category(self):
        token=self.login("customer")
        code,result=self.call("/services?category=Technology&q=laptop",token=token)
        self.assertEqual(code,200)
        self.assertEqual([s["id"] for s in result["services"]],[2])
    def test_03_booking_and_provider_access(self):
        customer=self.login("customer")
        provider=self.login("provider")
        other=self.login("provider2")
        code,result=self.call("/bookings","POST",{"service_id":1},customer)
        self.assertEqual(code,201)
        booking=result["booking"]
        path=f'/bookings/{booking["id"]}'
        self.assertEqual(self.call("/bookings","POST",{"service_id":1},customer)[0],409)
        self.assertEqual(self.call("/bookings","POST",{"service_id":2},provider)[0],403)
        self.assertEqual(self.call(path,"PATCH",{"status":"accepted"},customer)[0],403)
        self.assertEqual(self.call(path,"PATCH",{"status":"accepted"},other)[0],404)
        self.assertEqual(self.call(path,"PATCH",{"status":"completed"},provider)[0],409)
        self.assertEqual(self.call(path,"PATCH",{"status":"accepted"},provider)[0],200)
        self.assertEqual(self.call(path,"PATCH",{"status":"completed"},provider)[0],200)
        self.assertEqual(self.call("/bookings",token=customer)[1]["bookings"][0]["status"],"completed")
        self.assertEqual(self.call("/bookings",token=other)[1]["bookings"],[])
    def test_04_logout_invalidates_session(self):
        token=self.login("customer")
        self.assertEqual(self.call("/auth/logout","POST",{},token)[0],200)
        self.assertEqual(self.call("/bookings",token=token)[0],401)
    def test_05_reject_non_loopback_origin(self):
        self.assertEqual(self.call("/services",extra={"Origin":"https://example.com"})[0],403)
    def test_06_invalid_service_and_price_tampering(self):
        token=self.login("customer")
        self.assertEqual(self.call("/bookings","POST",{"service_id":999},token)[0],422)
        code,result=self.call("/bookings","POST",{"service_id":2,"price_minor":1},token)
        self.assertEqual(code,201)
        self.assertEqual(result["booking"]["price_minor"],350000)

if __name__=="__main__":
    unittest.main()
