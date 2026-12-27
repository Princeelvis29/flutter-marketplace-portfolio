import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:arktech_marketplace_demo/api.dart';

void main() {
  test('login sends JSON and services uses bearer token with filters', () async {
    final api = MarketApi(MockClient((request) async {
      if (request.url.path == '/auth/login') {
        expect(request.method, 'POST');
        expect(jsonDecode(request.body)['email'], 'customer@example.test');
        return http.Response('{"token":"test-token","user":{"name":"Test","role":"customer"}}', 200);
      }
      expect(request.headers['authorization'], 'Bearer test-token');
      expect(request.url.queryParameters['category'], 'Technology');
      expect(request.url.queryParameters['q'], 'laptop');
      return http.Response('{"services":[{"id":2,"title":"Laptop","category":"Technology","provider":"Test","description":"Fictional","price_minor":350000}]}', 200);
    }), base: Uri.parse('http://127.0.0.1:8765'));
    final user = await api.login('customer@example.test','demo');
    expect(user.role,'customer');
    final list = await api.services(query:'laptop',category:'Technology');
    expect(list.single.priceMinor,350000);
    expect(money(list.single.priceMinor),'₦3500.00');
  });

  test('booking uses server-controlled price and provider transition', () async {
    final api = MarketApi(MockClient((r) async {
      if(r.method=='POST') {
        expect(r.url.path,'/bookings');
        expect(jsonDecode(r.body),{'service_id':3});
        return http.Response('{"booking":{}}',201);
      }
      expect(r.method,'PATCH');
      expect(r.url.path,'/bookings/4');
      expect(jsonDecode(r.body),{'status':'accepted'});
      return http.Response('{"booking":{}}',200);
    }),base:Uri.parse('http://127.0.0.1:8765'));
    await api.book(3);
    await api.update(4,'accepted');
  });

  test('API failure carries server message', () async {
    final api = MarketApi(MockClient((_) async => http.Response('{"error":"Invalid demo credentials."}',401)),base:Uri.parse('http://127.0.0.1:8765'));
    await expectLater(api.login('wrong','wrong'),throwsA(isA<ApiFailure>().having((e)=>e.message,'message','Invalid demo credentials.')));
  });

  test('logout removes bearer token', () async {
    final api = MarketApi(MockClient((r) async {
      if(r.url.path=='/auth/login') return http.Response('{"token":"test-token","user":{"name":"Demo","role":"customer"}}',200);
      if(r.url.path=='/auth/logout') {
        expect(r.headers['authorization'],'Bearer test-token');
        return http.Response('{"ok":true}',200);
      }
      expect(r.headers['authorization'],isNull);
      return http.Response('{"bookings":[]}',200);
    }),base:Uri.parse('http://127.0.0.1:8765'));
    await api.login('demo','demo');
    await api.logout();
    expect(await api.bookings(),isEmpty);
  });
}
