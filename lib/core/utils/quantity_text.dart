/// "×2" for display inside Hebrew text, wrapped in a left-to-right isolate.
/// Without it the "×" attaches to the Hebrew word and the text shows as "2×".
String timesLtr(int quantity) => '\u2066×$quantity\u2069';
