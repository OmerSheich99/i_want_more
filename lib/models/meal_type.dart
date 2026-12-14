/// The three separate daily meals (PRD v1.0, FR-07 / FR-08).
enum MealType {
  breakfast('בוקר'),
  lunch('צהריים'),
  fruit('פרי');

  const MealType(this.labelHe);

  final String labelHe;
}
