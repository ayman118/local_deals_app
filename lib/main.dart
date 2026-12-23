import 'package:material_ui/material_ui.dart';

import 'accounts.dart';
import 'catalog.dart';
import 'deal.dart';
import 'deal_store.dart';
import 'product_card.dart';

void main() => runApp(const DealDrop());

class DealDrop extends StatelessWidget {
  const DealDrop({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DealDrop',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xfffbfdfc),
      colorScheme: ColorScheme.fromSeed(seedColor: green)
          .copyWith(primary: green, onSurface: ink, surface: Colors.white),
    ),
    home: const Home(),
  );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final store = DealStore();
  final search = TextEditingController();
  int tab = 0;
  String category = 'All', sort = 'Featured';
  static const labels = ['Discover', 'Saved', 'Alerts', 'Preferences'];
  static const icons = [
    Icons.explore_outlined,
    Icons.favorite_outline,
    Icons.notifications_outlined,
    Icons.tune,
  ];
  @override
  void initState() {
    super.initState();
    store.addListener(update);
    store.start();
  }

  void update() {
    if (!mounted) return;
    setState(() {});
    if (store.notice.isNotEmpty) {
      final message = store.notice;
      store.notice = '';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              duration: const Duration(seconds: 3),
            ),
          );
      });
    }
  }

  @override
  void dispose() {
    store.dispose();
    search.dispose();
    super.dispose();
  }

  void navigate(int value) {
    setState(() {
      tab = value;
      category = 'All';

      sort = 'Featured';
      search.clear();
    });
    if (tab == 2) store.markRead();
  }

  Widget cityPicker() => PopupMenuButton<String>(
    tooltip: 'Choose city',
    initialValue: store.city,
    onSelected: (value) {
      store.city = value;
      store.commit();
    },
    itemBuilder: (_) => [
      for (final city in cities) PopupMenuItem(value: city, child: Text(city)),
    ],
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.location_on_outlined, color: green, size: 19),
        Text(store.city, style: const TextStyle(fontWeight: FontWeight.bold)),
        const Icon(Icons.expand_more, size: 19),
      ],
    ),
  );
  Widget preferences() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AccountPanel(store),
      const Text('Choose what triggers your alerts.'),
      const SizedBox(height: 24),
      const Text('Shopping city', style: heading),
      const SizedBox(height: 10),
      cityPicker(),
      const SizedBox(height: 24),
      const Text('Interests', style: heading),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final cat in categories)
            FilterChip(
              label: Text(cat),
              selected: store.interests.contains(cat),
              onSelected: (v) {
                if (v) {
                  store.interests.add(cat);
                } else if (store.interests.length > 1) {
                  store.interests.remove(cat);
                }
                store.commit();
              },
            ),
        ],
      ),
      const SizedBox(height: 22),
      Text('Minimum discount • ${store.minimum}%', style: heading),
      Slider(
        value: store.minimum.toDouble(),
        min: 0,
        max: 90,
        divisions: 18,
        onChanged: (v) => setState(() => store.minimum = v.round()),
        onChangeEnd: (_) => store.commit(),
      ),
      Text(
        '${store.deals.where(store.matches).length} current offers match. Changes save automatically.',
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: () => navigate(2),
        child: const Text('View alerts'),
      ),
      const Divider(height: 50),
      const Text('Connection', style: heading),
      Text(store.status),
      TextButton.icon(
        icon: const Icon(Icons.refresh),
        onPressed: store.refresh,
        label: const Text('Check again'),
      ),
      const Text(
        'Jumia offers are nationwide. Check delivery for your city on Jumia. Alerts run while the app is open.',
      ),
    ],
  );
  static const heading = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    letterSpacing: -.5,
  );
  Widget filters() => Column(
    children: [
      TextField(
        controller: search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Search deals or stores',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: Colors.white,
          suffixIcon: search.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(search.clear),
                ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xffdee8e3)),
          ),
        ),
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final cat in ['All', ...categories])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: category == cat,
                  showCheckmark: false,
                  selectedColor: ink,
                  labelStyle: TextStyle(
                    color: category == cat ? Colors.white : ink,
                    fontWeight: FontWeight.bold,
                  ),
                  shape: const StadiumBorder(),
                  label: Text(cat),
                  onSelected: (_) => setState(() => category = cat),
                ),
              ),
          ],
        ),
      ),
    ],
  );
  Widget menu(
    String label,
    String selected,
    List<String> values,
    ValueChanged<String> action,
  ) => PopupMenuButton<String>(
    tooltip: label,
    onSelected: action,
    initialValue: selected,
    itemBuilder: (_) => [
      for (final opt in values) PopupMenuItem(value: opt, child: Text(opt)),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(selected, style: const TextStyle(fontWeight: FontWeight.bold)),
          const Icon(Icons.expand_more, size: 18),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width > 790;
    final list = switch (tab) {
      1 => [...store.saved],
      2 => store.alerts,
      _ => store.deals,
    };
    final q = search.text.trim().toLowerCase();
    list.removeWhere(
      (d) =>
          (category != 'All' && d.cat != category) ||
          !'${d.name} ${d.store} ${d.cat}'.toLowerCase().contains(q),
    );
    if (sort == 'Lowest price') list.sort((a, b) => a.price.compareTo(b.price));
    if (sort == 'Biggest discount') {
      list.sort((a, b) => b.discount.compareTo(a.discount));
    }
    final Deal? hero =
        tab == 0 &&
            sort == 'Featured' &&
            q.isEmpty &&
            category == 'All' &&
            list.length > 1
        ? list.removeAt(0)
        : null;
    Widget navIcon(int i) =>
        Badge(isLabelVisible: i == 2 && store.unread, child: Icon(icons[i]));
    final cols = width >= 1050
        ? 4
        : width >= 710
        ? 3
        : width < 340
        ? 1
        : 2;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        backgroundColor: Colors.white,
        title: Row(
          children: [
            const Icon(Icons.percent_rounded, color: green),
            const SizedBox(width: 5),
            const Text(
              'DealDrop',
              style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -1),
            ),
            if (wide) ...[
              const Spacer(),
              for (int i = 0; i < 4; i++)
                TextButton.icon(
                  onPressed: () => navigate(i),
                  icon: navIcon(i),
                  label: Text(labels[i]),
                  style: TextButton.styleFrom(
                    foregroundColor: i == tab ? green : Colors.blueGrey,
                  ),
                ),
            ],
            const Spacer(),
            cityPicker(),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              height: 69,
              indicatorColor: mint,
              selectedIndex: tab,
              onDestinationSelected: navigate,
              destinations: [
                for (int i = 0; i < 4; i++)
                  NavigationDestination(icon: navIcon(i), label: labels[i]),
              ],
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1150),
          child: CustomScrollView(
            key: ValueKey(tab),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          'Discover deals',
                          'Saved deals',
                          'Deal alerts',
                          'Preferences',
                        ][tab],
                        style: TextStyle(
                          fontSize: wide ? 35 : 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1,
                        ),
                      ),
                      if (tab == 0) Text('Online offers from Jumia Morocco.'),
                      const SizedBox(height: 16),
                      if (tab == 3) preferences(),
                      if (tab == 0) filters(),
                      if (hero != null) ...[
                        const SizedBox(height: 12),
                        Spotlight(hero, store),
                        const SizedBox(height: 12),
                      ],
                      if (tab == 2) ...[
                        Text(
                          '${store.minimum}% off or more • ${store.interests.join(", ")}',
                        ),
                      ],
                      if (tab == 0)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Jumia Morocco',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            menu('Sort', sort, [
                              'Featured',
                              'Biggest discount',
                              'Lowest price',
                            ], (value) => setState(() => sort = value)),
                          ],
                        ),
                      if (tab != 3 && list.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 30),
                          child: Text(
                            tab == 1
                                ? 'Tap a heart to save a deal.'
                                : tab == 2
                                ? 'No matches yet. Adjust your preferences.'
                                : store.online.isEmpty
                                ? store.status
                                : 'No matches. Try another category or search.',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (tab != 3)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 14,
                      mainAxisExtent: wide ? 294 : 251,
                    ),
                    itemCount: list.length,
                    itemBuilder: (_, i) => ProductCard(list[i], store, i),
                  ),
                ),
              if (tab != 3)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Online prices may change.\n${store.status}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
