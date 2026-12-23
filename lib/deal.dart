typedef Json = Map<String, dynamic>;

class Deal {
  final String id, name, store, cat, img;
  final String? city, url;
  final num price, old;
  const Deal({
    required this.id,
    required this.name,
    required this.store,
    required this.cat,
    required this.img,
    required this.price,
    required this.old,
    this.city,
    this.url,
  });
  int get discount => ((1 - price / old) * 100).round();
  String get key => '$id@${price.toStringAsFixed(2)}';
  factory Deal.fromJson(Json d) => Deal(
    id: d['id'],
    name: d['name'],
    store: d['store'],
    cat: d['cat'],
    img: d['img'],
    price: d['price'],
    old: d['old'],
    city: d['city'],
    url: d['url'],
  );
  Json toJson() => {
    'id': id,
    'name': name,
    'store': store,
    'cat': cat,
    'img': img,
    'price': price,
    'old': old,
    'city': city,
    'url': url,
  };
}

String dh(num n) => '${n.toStringAsFixed(n % 1 == 0 ? 0 : 2)} DH';
