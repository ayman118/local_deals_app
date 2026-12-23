import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'deal.dart';
import 'deal_store.dart';

Future<void> openSite(BuildContext context, String address) async {
  final uri = Uri.tryParse(address);
  try {
    if (uri != null &&
        uri.scheme == 'https' &&
        await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {}
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Impossible d’ouvrir ce lien.')),
    );
  }
}

String mapSearch(String shop, String city) => Uri.https(
  'www.google.com',
  '/maps/search/',
  {'api': '1', 'query': '$shop, $city, Maroc'},
).toString();

class Catalogues extends StatefulWidget {
  final DealStore store;
  final bool online;
  final String? selected;
  final ValueChanged<String?> select;
  const Catalogues({
    super.key,
    required this.store,
    required this.online,
    required this.selected,
    required this.select,
  });
  @override
  State<Catalogues> createState() => _CataloguesState();
}

class _CataloguesState extends State<Catalogues> {
  late Future<Json> data = widget.store.catalogues(widget.store.city);
  void browse(Json result) {
    final local = !widget.online;
    final shops = local
        ? (result['local'] as List).cast<Json>()
        : [
            ...(result['sites'] as List).cast<Json>(),
            ...(result['additional'] as List).cast<Json>(),
          ];
    final city = widget.store.city;
    String query = '';
    showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (ctx, update) {
          final matches = shops
              .where((s) => s['name'].toString().toLowerCase().contains(query))
              .toList();
          return AlertDialog(
            title: Text(local ? 'Magasins à $city' : 'Boutiques en ligne'),
            content: SizedBox(
              width: 490,
              height: 480,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Rechercher une enseigne',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) =>
                        update(() => query = v.toLowerCase().trim()),
                  ),
                  if (local)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Choisissez un magasin pour charger ses promotions Glovo.',
                      ),
                    ),
                  Expanded(
                    child: matches.isEmpty
                        ? const Center(child: Text('Aucune enseigne trouvée.'))
                        : ListView.builder(
                            itemCount: matches.length,
                            itemBuilder: (_, i) {
                              final s = matches[i];
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(s['name']),
                                onTap: () {
                                  if (!local) {
                                    openSite(context, s['url']);
                                    return;
                                  }
                                  Navigator.pop(dialog);
                                  widget.select(s['id']);
                                },
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (local)
                                      IconButton(
                                        tooltip: 'Chercher sur la carte',
                                        icon: const Icon(Icons.map_outlined),
                                        onPressed: () => openSite(
                                          context,
                                          mapSearch(s['name'], city),
                                        ),
                                      ),
                                    IconButton(
                                      tooltip: 'Ouvrir le site',
                                      icon: const Icon(Icons.open_in_new),
                                      onPressed: () =>
                                          openSite(context, s['url']),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Fermer'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final sources = store.sources
        .where((s) => s['local'] != widget.online)
        .toList();
    final pending = store.loading || sources.any((s) => s['loading'] == true);
    final failed = sources.where((s) => s['failed'] == true).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.online
                    ? 'Promotions en ligne'
                    : 'Offres à ${store.city}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              onPressed: pending ? null : store.refresh,
              tooltip: 'Actualiser',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        FutureBuilder<Json>(
          future: data,
          builder: (ctx, snap) {
            if (snap.hasError) {
              return TextButton(
                onPressed: () =>
                    setState(() => data = store.catalogues(store.city)),
                child: const Text('Recharger les magasins'),
              );
            }
            if (!snap.hasData) return const LinearProgressIndicator();
            final result = snap.data!;
            final local = (result['local'] as List).cast<Json>();
            final choices = widget.online
                ? sources
                : local
                      .where(
                        (s) =>
                            local.indexOf(s) < 3 || s['id'] == widget.selected,
                      )
                      .toList();
            return Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(widget.online ? 'Toutes' : 'Sélection locale'),
                  selected: widget.selected == null,
                  onSelected: (_) => widget.select(null),
                ),
                for (final s in choices)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(s['name']),
                    selected:
                        widget.selected ==
                        (widget.online ? s['name'] : s['id']),
                    onSelected: (v) => widget.select(
                      v ? (widget.online ? s['name'] : s['id']) : null,
                    ),
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.storefront),
                  onPressed: () => browse(result),
                  label: Text(
                    widget.online
                        ? 'Tous les sites'
                        : 'Voir les ${local.length} magasins',
                  ),
                ),
                if (!widget.online && widget.selected != null)
                  TextButton.icon(
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Ouvrir Glovo'),
                    onPressed: () => openSite(
                      context,
                      local.firstWhere(
                        (s) => s['id'] == widget.selected,
                      )['url'],
                    ),
                  ),
              ],
            );
          },
        ),
        if (pending)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          ),
        if (!store.connected && !pending)
          const Text('Serveur inaccessible. Vérifiez que DealDrop est lancé.'),
        if (failed.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              '${failed.length} source(s) sans nouvelles remises',
              style: const TextStyle(fontSize: 13),
            ),
            children: [
              for (final s in failed)
                ListTile(
                  dense: true,
                  title: Text(s['name']),
                  subtitle: Text(
                    s['count'] > 0
                        ? 'Derniers prix enregistrés • à vérifier'
                        : 'Indisponible ou aucune réduction vérifiable',
                  ),
                ),
            ],
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}
