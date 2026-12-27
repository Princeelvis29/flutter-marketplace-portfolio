import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:arktech_marketplace_demo/api.dart';
import 'package:arktech_marketplace_demo/main.dart';

void main() {
  testWidgets('customer sign in, discovery and request navigation', (tester) async {
    final api=MarketApi(MockClient((r) async {
      if(r.url.path=='/auth/login') return http.Response('{"token":"fictional","user":{"name":"Demo","role":"customer"}}',200);
      if(r.url.path=='/services') return http.Response('{"services":[{"id":1,"title":"Laptop diagnostics","category":"Technology","provider":"Demo","description":"Fictional assessment","price_minor":350000}]}',200);
      if(r.method=='POST' && r.url.path=='/bookings') return http.Response('{"booking":{}}',201);
      return http.Response('{"bookings":[{"id":1,"title":"Laptop diagnostics","price_minor":350000,"status":"requested"}]}',200);
    }),base:Uri.parse('http://127.0.0.1:8765'));
    await tester.pumpWidget(MarketApp(api:api));
    expect(find.text('Sign in'),findsOneWidget);
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Discover services'),findsOneWidget);
    expect(find.text('Laptop diagnostics'),findsOneWidget);
    final requestButton = find.widgetWithText(FilledButton, 'Request service');
    await tester.drag(find.byType(ListView), const Offset(0, -280));
    await tester.pumpAndSettle();
    await tester.ensureVisible(requestButton);
    await tester.pumpAndSettle();
    expect(requestButton.hitTestable(), findsOneWidget);
    await tester.tap(requestButton);
    await tester.pumpAndSettle();
    expect(find.text('My requests'),findsOneWidget);
    expect(find.text('requested'),findsOneWidget);
  });

  testWidgets('provider sees assigned requests and acceptance controls', (tester) async {
    final api=MarketApi(MockClient((r) async {
      if(r.url.path=='/auth/login') return http.Response('{"token":"fictional","user":{"name":"Demo Provider","role":"provider"}}',200);
      return http.Response('{"bookings":[{"id":1,"title":"Fictional service","price_minor":450000,"status":"requested"}]}',200);
    }),base:Uri.parse('http://127.0.0.1:8765'));
    await tester.pumpWidget(MarketApp(api:api));
    await tester.tap(find.text('Use provider'));
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Assigned requests'),findsOneWidget);
    expect(find.text('Accept'),findsOneWidget);
    expect(find.text('Decline'),findsOneWidget);
    expect(find.byType(NavigationBar),findsNothing);
  });
}
