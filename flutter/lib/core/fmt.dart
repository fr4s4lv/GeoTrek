String two(int n) => n.toString().padLeft(2, '0');
String hm(DateTime? d) => d == null ? '–' : '${two(d.hour)}:${two(d.minute)}';
String deg(double v, [int dec = 1]) => '${v.toStringAsFixed(dec).replaceAll('.', ',')}°';
String fnum(double v, [int dec = 1]) => v.toStringAsFixed(dec).replaceAll('.', ',');
const _dirs = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
String cardinal(double az) => _dirs[((az + 22.5) % 360 ~/ 45) % 8];
String duration(Duration d) => '${d.inHours} h ${two(d.inMinutes % 60)} min';
