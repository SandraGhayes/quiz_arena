/// A question category from Open Trivia DB, for example
/// {"id": 9, "name": "General Knowledge"} from api_category.php.
class TriviaCategory {
  final int id;
  final String name;

  const TriviaCategory({required this.id, required this.name});

  factory TriviaCategory.fromJson(Map<String, dynamic> json) {
    return TriviaCategory(
      id: json['id'] as int,
      name: json['name'] as String,
    );
  }

  // Same shape as the JSON, so it can also be saved as a database row.
  factory TriviaCategory.fromMap(Map<String, dynamic> map) =>
      TriviaCategory.fromJson(map);

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name};
  }
}
