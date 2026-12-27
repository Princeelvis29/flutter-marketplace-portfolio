import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api.dart';

void main() {
  const endpoint = String.fromEnvironment('MARKET_API', defaultValue: 'http://127.0.0.1:8765');
  runApp(MarketApp(api: MarketApi(http.Client(), base: Uri.parse(endpoint))));
}

class MarketApp extends StatelessWidget {
  const MarketApp({super.key, required this.api});
  final MarketApi api;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ARKTECH Service Market',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF147D80)),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFF3F6FA),
    ),
    home: MarketHome(api: api),
  );
}

class MarketHome extends StatefulWidget {
  const MarketHome({super.key, required this.api});
  final MarketApi api;
  @override
  State<MarketHome> createState() => _MarketHomeState();
}

class _MarketHomeState extends State<MarketHome> {
  MarketUser? user;
  bool busy = false;
  String? message;
  String category = '';
  int page = 0;
  List<ServiceOffer> offers = [];
  List<Booking> bookings = [];
  final email = TextEditingController(text: 'customer@example.test');
  final password = TextEditingController(text: 'LocalDemoOnly!2026');
  final search = TextEditingController();
  @override
  void dispose() {
    email.dispose(); password.dispose(); search.dispose(); super.dispose();
  }

  Future<void> operate(Future<void> Function() operation) async {
    if (busy) return;
    setState(() { busy = true; message = null; });
    try {
      await operation();
    } catch (e) {
      if (mounted) setState(() => message = e is ApiFailure ? e.message : 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> refresh() async {
    final u = user;
    if (u == null) return;
    final loaded = u.role == 'customer'
        ? await widget.api.services(query: search.text, category: category)
        : <ServiceOffer>[];
    final requests = await widget.api.bookings();
    if (!mounted) return;
    setState(() { offers = loaded; bookings = requests; });
  }

  Future<void> signIn() => operate(() async {
    final logged = await widget.api.login(email.text.trim(), password.text);
    if (!mounted) return;
    setState(() { user = logged; page = 0; category = ''; offers = []; bookings = []; search.clear(); });
    await refresh();
  });

  Future<void> signOut() => operate(() async {
    try {
      await widget.api.logout();
    } finally {
      if (mounted) setState(() { user = null; offers = []; bookings = []; page = 0; });
    }
  });

  void chooseAccount(String role) {
    email.text = '$role@example.test';
    password.text = 'LocalDemoOnly!2026';
  }

  Widget heading(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF143047))),
      const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: Color(0xFF526778))),
    ],
  );

  Widget loginPanel() => Center(
    child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Card(child: Padding(padding: const EdgeInsets.all(26), child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.handshake_outlined, size: 54, color: Color(0xFF147D80)),
          const SizedBox(height: 20), heading('Find the right service', 'Sign in to the fictional local marketplace.'),
          const SizedBox(height: 22),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(onPressed: busy ? null : () => chooseAccount('customer'), child: const Text('Use customer')),
            OutlinedButton(onPressed: busy ? null : () => chooseAccount('provider'), child: const Text('Use provider')),
          ]),
          const SizedBox(height: 14),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: Colors.white, labelText: 'Email')),
          const SizedBox(height: 12),
          TextField(controller: password, obscureText: true, decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: Colors.white, labelText: 'Password')),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : signIn, child: const Text('Sign in')),
          if (message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(message!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 10), const Text('Demo accounts only. Do not enter real credentials.', style: TextStyle(color: Color(0xFF526778))),
        ],
      ))),
    )),
  );

  Widget browsePanel() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    heading('Discover services', 'Browse fictional offers and submit a service request.'),
    const SizedBox(height: 18),
    Row(children: [
      Expanded(child: TextField(controller: search, onSubmitted: (_) => operate(refresh), decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: Colors.white, prefixIcon: Icon(Icons.search), hintText: 'Search services'))),
      const SizedBox(width: 8),
      FilledButton(onPressed: busy ? null : () => operate(refresh), child: const Text('Search')),
    ]),
    const SizedBox(height: 12),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final c in ['', 'Home care', 'Technology', 'Professional'])
        ChoiceChip(label: Text(c.isEmpty ? 'All' : c), selected: category == c, onSelected: busy ? null : (_) {
          setState(() => category = c); operate(refresh);
        }),
    ]),
    const SizedBox(height: 18),
    if (offers.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('No matching services. Try another search.')),
    LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth >= 900 ? 3 : box.maxWidth >= 600 ? 2 : 1;
      const spacing = 14.0;
      final width = (box.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(spacing: spacing, runSpacing: spacing, children: [
        for (final offer in offers) SizedBox(width: width, child: offerCard(offer)),
      ]);
    }),
  ]);

  Widget offerCard(ServiceOffer offer) => Card(child: Padding(
    padding: const EdgeInsets.all(18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFFE4F4F3), borderRadius: BorderRadius.circular(12)),
        child: Icon(offer.category == 'Technology' ? Icons.computer : offer.category == 'Home care' ? Icons.home_work_outlined : Icons.work_outline, color: const Color(0xFF147D80))),
      const SizedBox(height: 12),
      Text(offer.category, style: const TextStyle(color: Color(0xFF147D80), fontWeight: FontWeight.w600)),
      Text(offer.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6), Text(offer.provider), const SizedBox(height: 8), Text(offer.description, style: const TextStyle(color: Color(0xFF526778))),
      const SizedBox(height: 16),
      Text(money(offer.priceMinor), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, child: FilledButton.tonal(onPressed: busy ? null : () => operate(() async {
        await widget.api.book(offer.id);
        if (!mounted) return;
        setState(() => page = 1);
        await refresh();
      }), child: const Text('Request service'))),
    ]),
  ));

  Widget bookingPanel() {
    final provider = user?.role == 'provider';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading(provider ? 'Assigned requests' : 'My requests', provider ? 'Review and progress requests assigned to you.' : 'Track your service requests.'),
      const SizedBox(height: 16),
      if (bookings.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(24), child: Text('No requests yet.'))),
      for (final b in bookings)
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Card(child: Padding(
          padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('#${b.id} · ${b.title}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Chip(label: Text(b.status)), Text(money(b.priceMinor)),
            ]),
            if (provider && (b.status == 'requested' || b.status == 'accepted')) ...[
              const SizedBox(height: 10), Wrap(spacing: 8, runSpacing: 8, children: [
                for (final state in b.status == 'requested' ? ['accepted', 'declined'] : ['completed'])
                  FilledButton.tonal(onPressed: busy ? null : () => operate(() async {
                    await widget.api.update(b.id, state); await refresh();
                  }), child: Text(state == 'accepted' ? 'Accept' : state == 'declined' ? 'Decline' : 'Complete')),
              ]),
            ],
          ]),
        ))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final u = user;
    return Scaffold(
      appBar: AppBar(title: const Text('ARKTECH Service Market'), backgroundColor: const Color(0xFF143047), foregroundColor: Colors.white, actions: u == null ? [] : [
        IconButton(onPressed: busy ? null : () => operate(refresh), icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
        IconButton(onPressed: busy ? null : signOut, icon: const Icon(Icons.logout), tooltip: 'Sign out'),
      ]),
      body: u == null ? loginPanel() : Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: ListView(padding: const EdgeInsets.all(18), children: [
          Text('${u.name} · ${u.role}', style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF526778))),
          const SizedBox(height: 12),
          if (busy) const LinearProgressIndicator(),
          if (message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(message!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 8),
          if (u.role == 'customer' && page == 0) browsePanel() else bookingPanel(),
          const SizedBox(height: 24),
          const Text('Independent portfolio edition · Fictional data · Local REST API', style: TextStyle(color: Color(0xFF526778))),
        ]),
      )),
      bottomNavigationBar: u?.role == 'customer' ? NavigationBar(
        selectedIndex: page, onDestinationSelected: busy ? null : (value) { setState(() => page = value); operate(refresh); },
        destinations: const [NavigationDestination(icon: Icon(Icons.search), label: 'Discover'), NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Requests')],
      ) : null,
    );
  }
}
