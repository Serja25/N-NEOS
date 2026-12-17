import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final appearance = ValueNotifier(0);
bool gameMode = true;
int selectedGame = 0;
const gameNames = [
  ('Змейка', 'Snake'),
  ('Найди пару', 'Pairs'),
  ('Погаси свет', 'Lights out'),
];
bool english = false;
int palette = 0;
int portalMotion = 0;
int skyMotion = 0;
int skyColor = 0;
const skyNames = [
  ('Чёрный', 'Black'),
  ('Океан', 'Ocean'),
  ('Слива', 'Plum'),
  ('Хвоя', 'Pine'),
  ('Вишня', 'Cherry'),
  ('Графит', 'Graphite'),
  ('Бронза', 'Bronze'),
];
const skies = [
  Color(0xff000000),
  Color(0xff102959),
  Color(0xff381652),
  Color(0xff063d37),
  Color(0xff53152e),
  Color(0xff273343),
  Color(0xff492714),
];
const motions = [
  ('Классика', 'Classic'),
  ('Спираль', 'Spiral'),
  ('Волны', 'Waves'),
  ('Орбиты', 'Orbits'),
];
const backdrops = [
  ('Карта', 'Map'),
  ('Звёзды', 'Stars'),
  ('Сияние', 'Aurora'),
  ('Без движения', 'Still'),
];
const palettes = [
  ('Фиолетовый', 'Violet', Color(0xffb84eff), Color(0xff00d4ff)),
  ('Ледяной', 'Glacier', Color(0xff479aff), Color(0xff86faff)),
  ('Малахит', 'Malachite', Color(0xff00c796), Color(0xffbfff83)),
  ('Янтарь', 'Amber', Color(0xffff993e), Color(0xffffe39b)),
  ('Орхидея', 'Orchid', Color(0xffff64bd), Color(0xffb3a1ff)),
  ('Аврора', 'Aurora', Color(0xff47efcc), Color(0xffa995ff)),
  ('Затмение', 'Eclipse', Color(0xff8979ff), Color(0xffffb866)),
  ('Сапфир', 'Sapphire', Color(0xff668bff), Color(0xffcedaff)),
  ('Сакура', 'Sakura', Color(0xffff99cc), Color(0xffffdab7)),
  ('Титан', 'Titanium', Color(0xff9faec5), Color(0xfff1f7ff)),
  ('Пульсар', 'Pulsar', Color(0xffd0fa57), Color(0xff53eaff)),
  ('Квазар', 'Quasar', Color(0xff6fdfff), Color(0xffff80e9)),
];
String tr(String ru, String en) => english ? en : ru;
Future<void> loadAppearance() async {
  final p = await SharedPreferences.getInstance();
  portalMotion = (p.getInt('neos.motion') ?? 0).clamp(0, motions.length - 1);
  skyMotion = (p.getInt('neos.sky') ?? 0).clamp(0, backdrops.length - 1);
  skyColor = (p.getInt('neos.bg') ?? 0).clamp(0, skies.length - 1);
  selectedGame = (p.getInt('neos.selectedGame') ?? 0).clamp(
    0,
    gameNames.length - 1,
  );
  gameMode = p.getBool('neos.game') ?? true;
  english = p.getBool('neos.en') ?? false;
  palette = (p.getInt('neos.color') ?? 0).clamp(0, palettes.length - 1);
}

Future<void> changeAppearance({
  bool? en,
  int? color,
  bool? game,
  int? gameIndex,
  int? motion,
  int? sky,
  int? bg,
}) async {
  final p = await SharedPreferences.getInstance();
  if (motion != null) {
    await p.setInt('neos.motion', motion);
    portalMotion = motion;
  }
  if (sky != null) {
    await p.setInt('neos.sky', sky);
    skyMotion = sky;
  }
  if (bg != null) {
    await p.setInt('neos.bg', bg);
    skyColor = bg;
  }
  if (gameIndex != null) {
    await p.setInt('neos.selectedGame', gameIndex);
    selectedGame = gameIndex;
  }
  if (game != null) {
    await p.setBool('neos.game', game);
    gameMode = game;
  }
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
