import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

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
  Widget fallback(BuildContext c, Object error, StackTrace? stack) =>
      const Icon(Icons.shopping_bag_outlined, size: 52, color: green);
  return Image.network(
    d.img,
    fit: BoxFit.contain,
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    errorBuilder: fallback,
  );
}

Widget prices(Deal d) => Wrap(
  spacing: 8,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: [
    Text(
      dh(d.price),
      style: const TextStyle(
        color: green,
        fontWeight: FontWeight.w900,
        fontSize: 16,
      ),
    ),
    Text(
      dh(d.old),
      style: const TextStyle(
        decoration: TextDecoration.lineThrough,
        color: Colors.blueGrey,
        fontSize: 12,
      ),
    ),
  ],
);

void details(BuildContext context, DealStore store, Deal d) {
  final link = Uri.tryParse(d.url ?? '');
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
          Text('${d.store}  ·  ${d.city ?? "Online"}  ·  ${d.cat}'),
          Text(d.name, style: Theme.of(c).textTheme.headlineSmall),
          prices(d),
          const SizedBox(height: 10),
          Text('Save ${dh(d.old - d.price)} (${d.discount}%)'),
          const Text('Check price and delivery options on Jumia.'),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () {
                  store.toggle(d);
                  Navigator.pop(c);
                },
                icon: const Icon(Icons.favorite_outline),
                label: Text(store.isSaved(d) ? 'Remove' : 'Save deal'),
              ),
              if (link != null &&
                  link.scheme == 'https' &&
                  link.host == 'www.jumia.ma')
                OutlinedButton.icon(
                  onPressed: () =>
                      launchUrl(link, mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Jumia'),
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
                    color: d.url == null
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
                      tooltip: store.isSaved(d) ? 'Unsave' : 'Save',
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
                    '${d.store} · ${d.city ?? "Online"}',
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  prices(d),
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
                const Text(
                  'ϟ  DEAL OF THE DAY',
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
                  child: const Text('View deal  →'),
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
                        '${deal.discount}%\nOFF',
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
