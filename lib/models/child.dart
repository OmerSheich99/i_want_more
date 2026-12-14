/// A child in the kindergarten. Only a first name is stored (PRD F1, NFR-1.9).
class Child {
  const Child({required this.id, required this.name});

  final String id;
  final String name;

  /// First letter shown in the avatar circle until photos are added.
  String get initial =>
      name.isEmpty ? '?' : String.fromCharCode(name.runes.first);

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory Child.fromJson(Map<String, dynamic> json) =>
      Child(id: json['id'] as String, name: json['name'] as String);
}
