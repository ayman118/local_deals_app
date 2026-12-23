import 'package:material_ui/material_ui.dart';

import 'catalogues.dart';

import 'deal.dart';
import 'deal_store.dart';

const ink = Color(0xff12392f),
    green = Color(0xff007956),
    mint = Color(0xff91efc1);
const shades = [
  Color(0xffe6f5ef),
  Color(0xffe8effc),
  Color(0xffffede6),
  Color(0xffebe8fa),
  Color(0xfffff1dc),
];

Widget photo(Deal d) {
  Widget fallback(BuildContext c, Object error, StackTrace? stack) => Center(
    child: Icon(
      switch (d.cat) {
        'Sports' => Icons.sports_soccer,
        'Tech' => d.store == 'Steam' ? Icons.sports_esports : Icons.devices,
        'Mode' => Icons.checkroom,
        'Beauté' => Icons.spa_outlined,
        'Maison' => Icons.chair_outlined,
        _ => Icons.local_grocery_store_outlined,
      },
      size: 56,
      color: green,
    ),
  );
  if (d.img.isEmpty) return Builder(builder: (ctx) => fallback(ctx, '', null));
  return Image.network(
    d.img,
    fit: BoxFit.contain,
    webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
    errorBuilder: fallback,
  );
}

Widget prices(Deal d) => Wrap(
  spacing: 8,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: [
    Text(
      d.money(d.price),
      style: const TextStyle(
        color: green,
        fontWeight: FontWeight.w900,
        fontSize: 16,
      ),
    ),
    Text(
      d.money(d.old),
      style: const TextStyle(
        decoration: TextDecoration.lineThrough,
        color: Colors.blueGrey,
        fontSize: 12,
      ),
    ),
  ],
);

void details(BuildContext context, DealStore store, Deal d) {
  final map = d.city != null
      ? mapSearch(d.store, d.city!)
      : d.store == 'Jumia'
      ? mapSearch('Point relais Jumia', store.city)
      : null;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (c) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: SizedBox(height: 175, child: photo(d))),
          Text('${d.store}  ·  ${d.city ?? "En ligne"}  ·  ${d.cat}'),
          Text(d.name, style: Theme.of(c).textTheme.headlineSmall),
          prices(d),
          const SizedBox(height: 10),
          Text('Économie de ${d.money(d.old - d.price)} (${d.discount}%)'),
          if (d.archive ||
              (d.updated > 0 &&
                  DateTime.now().millisecondsSinceEpoch - d.updated > 900000))
            const Text(
              'Archive web • Tarif et disponibilité à confirmer sur le site.',
            ),
          if (d.updated > 0)
            Text(
              'Import du ${DateTime.fromMillisecondsSinceEpoch(d.updated).toLocal().toString().split(".").first}',
            ),
          Text(
            d.city == null
                ? 'Vérifiez le prix et la disponibilité sur le site.'
                : 'Prix Glovo selon l’adresse de livraison. La carte recherche l’enseigne dans la ville, la succursale exacte peut varier.',
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () {
                  store.toggle(d);
                  Navigator.pop(c);
                },
                icon: const Icon(Icons.favorite_outline),
                label: Text(
                  store.isSaved(d) ? 'Retirer' : 'Ajouter aux favoris',
                ),
              ),
              if (map != null)
                OutlinedButton.icon(
                  onPressed: () => openSite(c, map),
                  icon: const Icon(Icons.map_outlined),
                  label: Text(
                    d.city == null
                        ? 'Points relais Jumia'
                        : 'Chercher sur la carte',
                  ),
                ),
              if (d.url != null)
                OutlinedButton.icon(
                  onPressed: () => openSite(c, d.url!),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(
                    d.city == null ? 'Voir sur ${d.store}' : 'Voir sur Glovo',
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class ProductCard extends StatelessWidget {
  final Deal deal;
  final DealStore store;
  final int index;
  const ProductCard(this.deal, this.store, this.index, {super.key});
  @override
  Widget build(BuildContext context) {
    final d = deal;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xffdfeae5)),
        borderRadius: BorderRadius.circular(19),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => details(context, store, d),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: d.img.isEmpty
                        ? shades[(index + 1) % shades.length]
                        : Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 25, 12, 6),
                      child: photo(d),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 9,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: green,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          '−${d.discount}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                      ),
                      tooltip: store.isSaved(d) ? 'Retirer' : 'Enregistrer',
                      onPressed: () => store.toggle(d),
                      icon: Icon(
                        store.isSaved(d)
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: store.isSaved(d) ? Colors.redAccent : ink,
                        size: 19,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${d.archive ? "Archive · " : ""}${d.store} · ${d.city ?? "En ligne"}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.blueGrey,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    d.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  FittedBox(child: prices(d)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Spotlight extends StatelessWidget {
  final Deal deal;
  final DealStore store;
  const Spotlight(this.deal, this.store, {super.key});
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 640;
    return Container(
      height: wide ? 245 : 205,
      padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xffcef9df), mint, Color(0xff57deb3)],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  (deal.archive ? 'ARCHIVE • ' : '') + deal.store.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  deal.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: wide ? 28 : 17,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                FittedBox(child: prices(deal)),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: ink),
                  onPressed: () => details(context, store, deal),
                  child: const Text('Voir l’offre  →'),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x55ffffff),
                  ),
                ),
                Transform.rotate(angle: 0, child: photo(deal)),
                Align(
                  alignment: const Alignment(-1, -0.72),
                  child: Transform.rotate(
                    angle: -.18,
                    child: CircleAvatar(
                      radius: wide ? 34 : 24,
                      backgroundColor: const Color(0xfffff292),
                      child: Text(
                        '−${deal.discount}%',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: ink,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
