import 'models.dart';

const sabriniteaMenuItems = [
  FoodItem(
    id: 'sabrinitea-chicken-rice-meal',
    name: 'Chicken Rice Meal',
    restaurant: 'Sabrinitea',
    category: 'Meals',
    description: 'Roast chicken served with rice.',
    price: 130,
    imageUrl: 'assets/images/sabrinitea/sabrinitea_rice_meal.jpg',
  ),
  FoodItem(
    id: 'sabrinitea-snack-box',
    name: 'Snack Box',
    restaurant: 'Sabrinitea',
    category: 'Snacks',
    description: 'A savory assortment of Sabrinitea snacks.',
    price: 95,
    imageUrl: 'assets/images/sabrinitea/sabrinitea_snacks.jpg',
  ),
  FoodItem(
    id: 'sabrinitea-halo-halo',
    name: 'Halo-Halo',
    restaurant: 'Sabrinitea',
    category: 'Desserts',
    description: 'A Filipino shaved-ice dessert with sweet toppings.',
    price: 85,
    imageUrl: 'assets/images/sabrinitea/sabrinitea_halo_halo.jpg',
  ),
];

const mixBrewMenuItems = [
  FoodItem(
    id: 'mix-brew-drinks',
    name: 'Drinks Menu',
    restaurant: 'Mix & Brew',
    category: 'Drinks',
    description: 'Coffee, mocktails, lemonade, iced tea, shakes, and more.',
    price: 70,
    imageUrl: 'assets/images/mix_brew/mix_brew_drinks.jpg',
  ),
  FoodItem(
    id: 'mix-brew-bilao-meals',
    name: 'Bilao Meals',
    restaurant: 'Mix & Brew',
    category: 'Bilao',
    description: 'Mukbang bilao meals and platter selections.',
    price: 599,
    imageUrl: 'assets/images/mix_brew/mix_brew_bilao_meals.jpg',
  ),
  FoodItem(
    id: 'mix-brew-rice-meals',
    name: 'Rice Meals',
    restaurant: 'Mix & Brew',
    category: 'Meals',
    description: 'Rice meals with chicken, pork, beef, and seafood choices.',
    price: 125,
    imageUrl: 'assets/images/mix_brew/mix_brew_rice_meals.jpg',
  ),
];

List<FoodItem> mergeSabriniteaMenuItems(Iterable<FoodItem> foods) {
  final menu = foods.toList();
  for (final item in sabriniteaMenuItems) {
    final alreadyInMenu = menu.any(
      (food) =>
          food.restaurant == item.restaurant &&
          food.name.trim().toLowerCase() == item.name.toLowerCase(),
    );
    if (!alreadyInMenu) menu.add(item);
  }
  return menu;
}

List<FoodItem> mergeBuiltInMenuItems(Iterable<FoodItem> foods) {
  final menu = mergeSabriniteaMenuItems(foods);
  for (final item in mixBrewMenuItems) {
    final alreadyInMenu = menu.any(
      (food) =>
          food.restaurant == item.restaurant &&
          food.name.trim().toLowerCase() == item.name.toLowerCase(),
    );
    if (!alreadyInMenu) menu.add(item);
  }
  return menu;
}

List<FoodItem> filterMenuItems({
  required Iterable<FoodItem> foods,
  required String restaurant,
  required String category,
  required String search,
}) {
  final query = search.trim().toLowerCase();
  return foods
      .where((food) => food.available)
      .where((food) => restaurant == 'All' || food.restaurant == restaurant)
      .where((food) => category == 'All' || food.category == category)
      .where(
        (food) =>
            query.isEmpty ||
            food.name.toLowerCase().contains(query) ||
            food.description.toLowerCase().contains(query),
      )
      .toList();
}
