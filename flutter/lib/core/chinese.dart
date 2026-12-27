import 'astro.dart';
import 'astrology.dart';
import 'sky_events.dart';

const stemChars = ['甲', '乙', '丙', '丁', '戊', '己', '庚', '辛', '壬', '癸'];
const stemPinyin = ['Jiǎ', 'Yǐ', 'Bǐng', 'Dīng', 'Wù', 'Jǐ', 'Gēng', 'Xīn', 'Rén', 'Guǐ'];
const branchChars = ['子', '丑', '寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥'];
const branchPinyin = ['Zǐ', 'Chǒu', 'Yín', 'Mǎo', 'Chén', 'Sì', 'Wǔ', 'Wèi', 'Shēn', 'Yǒu', 'Xū', 'Hài'];
const animals = ['Topo', 'Bue', 'Tigre', 'Coniglio', 'Drago', 'Serpente', 'Cavallo', 'Capra', 'Scimmia', 'Gallo', 'Cane', 'Maiale'];
const animalEmoji = ['🐀', '🐂', '🐅', '🐇', '🐉', '🐍', '🐎', '🐐', '🐒', '🐓', '🐕', '🐖'];
const elementNames = ['Legno', 'Fuoco', 'Terra', 'Metallo', 'Acqua'];
const elementGlyph = ['木', '火', '土', '金', '水'];
const branchElements = [4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4];

const animalTraits = [
  'Intelligente, adattabile e pieno di risorse; socievole e attento alle occasioni. Nella tradizione è l\'inizio del ciclo: la prontezza di chi sa cavarsela.',
  'Paziente, metodico e affidabile; persevera con tenacia e ama il lavoro ben fatto. Simbolo della terra coltivata e della costanza.',
  'Coraggioso, carismatico e passionale; ama l\'azione e non teme le sfide. Nella tradizione è il guardiano contro le sventure.',
  'Gentile, diplomatico e riservato; cerca l\'armonia e la quiete, con gusto per le cose belle. Associato alla prudenza e alla buona sorte.',
  'Energico, ambizioso e generoso; ha fiducia in sé e attira l\'attenzione. È l\'unico animale mitico del ciclo, emblema di potenza e fortuna.',
  'Riflessivo, intuitivo ed elegante; osserva a lungo prima di agire. Nella tradizione è legato alla saggezza e al fascino misterioso.',
  'Libero, vivace e socievole; ama il movimento, i viaggi e l\'indipendenza. Simbolo di slancio e di resistenza.',
  'Sensibile, creativo e pacifico; ama la compagnia e le arti, e cerca ambienti sereni. Associato alla gentilezza e alla fantasia.',
  'Curioso, ingegnoso e brillante; impara in fretta e ama giocare con le idee. Nella tradizione è l\'astuzia che risolve i problemi.',
  'Preciso, laborioso e sincero; attento ai dettagli, ama l\'ordine e dice ciò che pensa. Simbolo di puntualità e di cura.',
  'Leale, onesto e protettivo; ha un forte senso di giustizia e della parola data. Emblema di fedeltà.',
  'Generoso, sincero e conviviale; ama il comfort e gli affetti, e dà fiducia con facilità. Nella tradizione richiama abbondanza e serenità.',
];

const elementTexts = [
  'Legno: crescita, slancio, flessibilità e creatività; stagione primavera, direzione est.',
  'Fuoco: calore, entusiasmo, espressività e dinamismo; stagione estate, direzione sud.',
  'Terra: concretezza, equilibrio, cura e stabilità; il centro, il passaggio fra le stagioni.',
  'Metallo: rigore, determinazione, chiarezza e disciplina; stagione autunno, direzione ovest.',
  'Acqua: intuito, adattabilità, comunicazione e profondità; stagione inverno, direzione nord.',
];

List<int> trine(int a) => [a, (a + 4) % 12, (a + 8) % 12];
int secretFriend(int a) {
  const pairs = [(0, 1), (2, 11), (3, 10), (4, 9), (5, 8), (6, 7)];
  for (final p in pairs) {
    if (p.$1 == a) return p.$2;
    if (p.$2 == a) return p.$1;
  }
  return a;
}

int clashOf(int a) => (a + 6) % 12;

class Pillar {
  final int stem, branch;
  const Pillar(this.stem, this.branch);
  int get stemElement => stem ~/ 2;
  int get branchElement => branchElements[branch];
  bool get isYang => stem % 2 == 0;
}

// ---- calendario lunisolare (ora della Cina, UTC+8) ----
int _dn(double jd) => (jd + 0.5 + 8 / 24).floor();
double _newMoonJd(int k) {
  var j = 2451550.09766 + 29.530588861 * k;
  for (var i = 0; i < 6; i++) {
    j -= wrap180(preciseElongation(j)) / 12.19;
  }
  return j;
}

int _monthOfDay(int day) {
  final k0 = ((day - 2451550.1) / 29.530588861).floor();
  for (var k = k0 + 2; k >= k0 - 2; k--) {
    if (_dn(_newMoonJd(k)) <= day) return k;
  }
  return k0;
}

double _sunAtDayStart(int day) => sunLongitude(day - 0.5 - 8 / 24);

bool _hasZhongqi(int k) {
  final s = _dn(_newMoonJd(k)), e = _dn(_newMoonJd(k + 1));
  return (_sunAtDayStart(s) / 30).floor() != (_sunAtDayStart(e) / 30).floor();
}

double _solstice(int year) {
  var j = julianDate(DateTime.utc(year, 12, 21, 12));
  for (var i = 0; i < 6; i++) {
    j += wrap180(270 - sunLongitude(j)) / 0.9856;
  }
  return j;
}

class LunarDate {
  final int month, day;
  final bool leap;
  final int monthIndex; // numero della lunazione, per ritrovare l'inizio
  const LunarDate(this.month, this.day, this.leap, this.monthIndex);
}

int chinaDay(DateTime d) {
  final u = d.toUtc();
  return _dn(julianDate(u));
}

LunarDate lunarDateOfDay(int day, int gYear) {
  final k = _monthOfDay(day);
  var wsYear = gYear;
  if (_dn(_solstice(wsYear)) > day) wsYear--;
  final a = _monthOfDay(_dn(_solstice(wsYear)));
  final b = _monthOfDay(_dn(_solstice(wsYear + 1)));
  int? leapK;
  if (b - a == 13) {
    for (var i = a + 1; i < b; i++) {
      if (!_hasZhongqi(i)) {
        leapK = i;
        break;
      }
    }
  }
  final idx = k - a;
  var n = (11 + idx - 1) % 12 + 1;
  if (leapK != null && k >= leapK) n = (11 + (idx - 1) - 1) % 12 + 1;
  return LunarDate(n, day - _dn(_newMoonJd(k)) + 1, leapK == k, k);
}

/// Capodanno cinese (giorno civile in Cina) dell'anno gregoriano indicato.
DateTime lunarNewYear(int year) {
  final start = _monthOfDay(_dn(julianDate(DateTime.utc(year, 1, 15))));
  for (var k = start; k < start + 3; k++) {
    final d = _dn(_newMoonJd(k));
    final l = lunarDateOfDay(d, year);
    if (l.month == 1 && !l.leap) {
      return DateTime.utc(1970).add(Duration(days: d - 2440588));
    }
  }
  return DateTime.utc(year, 2, 1);
}

class ChineseReading {
  final int animal, yearStem, lunarYear, lunarMonth, lunarDay;
  final bool leap;
  final DateTime newYear;
  final Pillar year, month, day, hour;
  final List<int> elementCount;
  const ChineseReading(this.animal, this.yearStem, this.lunarYear, this.lunarMonth, this.lunarDay, this.leap, this.newYear, this.year, this.month, this.day, this.hour, this.elementCount);
  List<Pillar> get pillars => [hour, day, month, year];
}

int _jdn(int y, int m, int d) {
  final a = (14 - m) ~/ 12;
  final yy = y + 4800 - a;
  final mm = m + 12 * a - 3;
  return d + (153 * mm + 2) ~/ 5 + 365 * yy + yy ~/ 4 - yy ~/ 100 + yy ~/ 400 - 32045;
}

int _mod(int a, int n) => ((a % n) + n) % n;

ChineseReading chineseReading(DateTime date) {
  final day = chinaDay(date);
  final l = lunarDateOfDay(day, date.toUtc().add(const Duration(hours: 8)).year);
  final gMonth = date.toUtc().add(const Duration(hours: 8)).month;
  var ly = date.toUtc().add(const Duration(hours: 8)).year;
  if (l.month >= 11 && gMonth <= 2) ly--;
  final animal = _mod(ly - 4, 12);
  final yearStem = _mod(ly - 4, 10);

  // ora civile senza ora legale
  var adj = date;
  final jan = DateTime(date.year, 1, 1).timeZoneOffset, jul = DateTime(date.year, 7, 1).timeZoneOffset;
  final std = jan < jul ? jan : jul;
  if (date.timeZoneOffset > std) adj = date.subtract(date.timeZoneOffset - std);
  final hour = adj.hour;

  final jd = julianDate(date);
  final sl = bodyLongitude(ChartBody.sun, jd);
  var baziYear = date.year;
  if (date.month <= 2 && sl < 315 && sl > 200) baziYear--;
  final ys = _mod(baziYear - 4, 10), yb = _mod(baziYear - 4, 12);
  final yearP = Pillar(ys, yb);

  var offset = sl - 315;
  while (offset < 0) offset += 360;
  final monthIndex = offset ~/ 30 % 12;
  final monthBranch = (2 + monthIndex) % 12;
  final monthStem = ((ys % 5) * 2 + 2 + monthIndex) % 10;

  final dayIndex = _mod(_jdn(date.year, date.month, date.day) - 2451545 + 54, 60);
  final dayStem = dayIndex % 10, dayBranch = dayIndex % 12;
  final hourBranch = ((hour + 1) ~/ 2) % 12;
  final hourStem = ((dayStem % 5) * 2 + hourBranch) % 10;
  final mp = Pillar(monthStem, monthBranch), dp = Pillar(dayStem, dayBranch), hp = Pillar(hourStem, hourBranch);
  final counts = [0, 0, 0, 0, 0];
  for (final p in [yearP, mp, dp, hp]) {
    counts[p.stemElement]++;
    counts[p.branchElement]++;
  }
  return ChineseReading(animal, yearStem, ly, l.month, l.day, l.leap, lunarNewYear(ly), yearP, mp, dp, hp, counts);
}
