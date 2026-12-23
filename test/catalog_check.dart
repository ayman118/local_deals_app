import 'package:local_deals_app/catalog.dart';
import 'package:local_deals_app/deal.dart';

void main() {
  if (cities.isEmpty || categories.isEmpty) {
    throw StateError('Missing preferences');
  }
  const example = Deal(
    id: 'j1',
    name: 'Example',
    store: 'Jumia',
    cat: 'Tech',
    img: '',
    price: 75,
    old: 100,
  );
  if (Deal.fromJson(example.toJson()).discount != 25) {
    throw StateError('Incorrect discount');
  }
}
