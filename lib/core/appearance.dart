import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final appearance = ValueNotifier(0);
bool english = false;
int palette = 0;
const palettes = [
  ('Фиолетовый', 'Violet', Color(0xffb84eff), Color(0xff00d4ff)),
  ('Ледяной', 'Glacier', Color(0xff479aff), Color(0xff86faff)),
  ('Малахит', 'Malachite', Color(0xff00c796), Color(0xffbfff83)),
  ('Янтарь', 'Amber', Color(0xffff993e), Color(0xffffe39b)),
  ('Орхидея', 'Orchid', Color(0xffff64bd), Color(0xffb3a1ff)),
];
String tr(String ru, String en) => english ? en : ru;
Future<void> loadAppearance() async {
  final p = await SharedPreferences.getInstance();
  english = p.getBool('neos.en') ?? false;
  palette = (p.getInt('neos.color') ?? 0).clamp(0, palettes.length - 1);
}

Future<void> changeAppearance({bool? en, int? color}) async {
  final p = await SharedPreferences.getInstance();
  if (en != null) {
    await p.setBool('neos.en', en);
    english = en;
  }
  if (color != null) {
    await p.setInt('neos.color', color);
    palette = color;
  }
  appearance.value++;
}
