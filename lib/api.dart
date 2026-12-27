import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiFailure implements Exception {
  const ApiFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class MarketApi {
  MarketApi(this.client, {required this.base});
  final http.Client client;
  final Uri base;
  String? _token;

  Future<Map<String, dynamic>> _request(String method, String path,
      {Map<String, Object?>? data, Map<String, String>? query}) async {
    final uri = base.resolve(path).replace(queryParameters: query);
    final request = http.Request(method, uri);
    request.headers['Accept'] = 'application/json';
    if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
    if (data != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(data);
    }
    try {
      final response = await http.Response.fromStream(
        await client.send(request).timeout(const Duration(seconds: 10)),
      ).timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const ApiFailure('Unexpected response from the local API.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiFailure(decoded['error']?.toString() ?? 'Request failed.');
      }
      return decoded;
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw const ApiFailure('Cannot reach the local API. Check the API terminal.');
    }
  }

  Future<MarketUser> login(String email, String password) async {
    final result = await _request('POST', '/auth/login',
        data: {'email': email, 'password': password});
    final user = MarketUser.fromJson(result['user'] as Map<String, dynamic>);
    _token = result['token'] as String;
    return user;
  }
  Future<void> logout() async {
    try {
      await _request('POST', '/auth/logout', data: {});
    } finally {
      _token = null;
    }
  }

  Future<List<ServiceOffer>> services({String query = '', String category = ''}) async {
    final result = await _request('GET', '/services', query: {'q': query, 'category': category});
    return (result['services'] as List).map((e) => ServiceOffer.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<Booking>> bookings() async {
    final result = await _request('GET', '/bookings');
    return (result['bookings'] as List).map((e) => Booking.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> book(int serviceId) async {
    await _request('POST', '/bookings', data: {'service_id': serviceId});
  }

  Future<void> update(int id, String status) async {
    await _request('PATCH', '/bookings/$id', data: {'status': status});
  }
}

class MarketUser {
  const MarketUser(this.name, this.role);
  final String name, role;
  factory MarketUser.fromJson(Map<String, dynamic> json) =>
      MarketUser(json['name'] as String, json['role'] as String);
}

class ServiceOffer {
  const ServiceOffer(this.id, this.title, this.category, this.provider, this.description, this.priceMinor);
  final int id, priceMinor;
  final String title, category, provider, description;
  factory ServiceOffer.fromJson(Map<String, dynamic> j) => ServiceOffer(
    j['id'] as int, j['title'] as String, j['category'] as String,
    j['provider'] as String, j['description'] as String, j['price_minor'] as int,
  );
}
class Booking {
  const Booking(this.id, this.title, this.priceMinor, this.status);
  final int id, priceMinor;
  final String title, status;
  factory Booking.fromJson(Map<String, dynamic> j) =>
      Booking(j['id'] as int, j['title'] as String, j['price_minor'] as int, j['status'] as String);
}
String money(int amount) => '₦${(amount / 100).toStringAsFixed(2)}';
