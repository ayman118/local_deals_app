import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'deal.dart';
import 'deal_store.dart';

class Stores extends StatefulWidget {
  const Stores(this.store, this.city, {super.key});
  final DealStore store;
  final String city;
  @override
  State<Stores> createState() => _StoresState();
}

class _StoresState extends State<Stores> {
  late Future<Json> data = widget.store.stores(widget.city);
  String query = '';
  Future<void> open(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir la carte.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.city),
      actions: [
        IconButton(
          tooltip: 'Actualiser',
          icon: const Icon(Icons.refresh),
          onPressed: () =>
              setState(() => data = widget.store.stores(widget.city)),
        ),
      ],
    ),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Magasins à 12 km du centre • © OpenStreetMap contributors\nLes emplacements ne garantissent pas de promotions.',
          ),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Enseigne, par exemple Marjane',
            ),
            onChanged: (v) => setState(() => query = v.trim()),
          ),
          TextButton.icon(
            icon: const Icon(Icons.map_outlined),
            label: const Text('Rechercher sur la carte'),
            onPressed: () => open(
              Uri.https('www.openstreetmap.org', '/search', {
                'query':
                    '${query.isEmpty ? "Marjane" : query}, ${widget.city}, Maroc',
              }),
            ),
          ),
          Expanded(
            child: FutureBuilder<Json>(
              future: data,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData) {
                  return const Text(
                    'Annuaire indisponible. Réessayez ou utilisez la carte.',
                  );
                }
                final items = (snapshot.data!['items'] as List)
                    .cast<Json>()
                    .where(
                      (e) => e['name'].toString().toLowerCase().contains(
                        query.toLowerCase(),
                      ),
                    )
                    .toList();
                return ListView(
                  children: [
                    if (snapshot.data!['stale'] == true)
                      const Text('Derniers résultats enregistrés'),
                    if (items.isEmpty) const Text('Aucun magasin trouvé.'),
                    for (final e in items)
                      ListTile(
                        leading: const Icon(Icons.storefront),
                        title: Text(e['name']),
                        subtitle: Text(e['address']),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => open(Uri.parse(e['url'])),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
