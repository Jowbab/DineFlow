import 'package:dineflow/menu_catalog.dart';
import 'package:dineflow/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const coffeeTalkFood = FoodItem(
    id: 'coffeetalk-coffee',
    name: 'Iced Coffee',
    restaurant: 'CoffeeTalk',
    category: 'Coffee',
    description: 'Chilled coffee.',
    price: 100,
  );

  test('Sabrinitea menu items are filtered by restaurant and category', () {
    final menu = mergeSabriniteaMenuItems([coffeeTalkFood]);
    final sabriniteaFoods = filterMenuItems(
      foods: menu,
      restaurant: 'Sabrinitea',
      category: 'All',
      search: '',
    );

    expect(sabriniteaFoods, hasLength(3));
    expect(sabriniteaFoods.map((food) => food.category).toSet(), {
      'Meals',
      'Snacks',
      'Desserts',
    });
    expect(sabriniteaFoods.every((food) => food.price > 0), isTrue);
    expect(
      sabriniteaFoods.every(
        (food) => food.imageUrl.startsWith('assets/images/sabrinitea/'),
      ),
      isTrue,
    );

    final desserts = filterMenuItems(
      foods: menu,
      restaurant: 'Sabrinitea',
      category: 'Desserts',
      search: '',
    );
    expect(desserts.map((food) => food.name), ['Halo-Halo']);
  });

  test('Sabrinitea items do not appear in another restaurant filter', () {
    final foods = filterMenuItems(
      foods: mergeSabriniteaMenuItems([coffeeTalkFood]),
      restaurant: 'CoffeeTalk',
      category: 'All',
      search: '',
    );

    expect(foods, [coffeeTalkFood]);
  });
}
