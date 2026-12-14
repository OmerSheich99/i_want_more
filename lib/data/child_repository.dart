import '../models/child.dart';
import 'seed_data.dart';

/// Source of the kindergarten's children.
abstract class ChildRepository {
  Future<List<Child>> loadChildren();
}

/// Sprint 01: children come from fixed seed data.
class SeedChildRepository implements ChildRepository {
  const SeedChildRepository();

  @override
  Future<List<Child>> loadChildren() async => SeedData.children;
}
