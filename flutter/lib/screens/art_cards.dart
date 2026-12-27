import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/art.dart';
import '../core/theme.dart';
import 'stars_extra.dart';
import 'stars_screen.dart';

void showZoom(BuildContext context, String file, String title) {
  Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(title, style: const TextStyle(fontSize: 15))),
      body: InteractiveViewer(minScale: 0.8, maxScale: 8, child: Center(child: Image.asset('assets/art/$file', filterQuality: FilterQuality.high))),
    ),
  ));
}

/// Scheda con una o più immagini della cartella assets/art (se mancano, la scheda non compare).
class ArtCard extends StatelessWidget {
  final String title, note;
  final List<(String, String)> files; // (file, didascalia)
  final bool always, textOnlyIfMissing;
  const ArtCard({super.key, required this.title, required this.files, required this.note, this.always = false, this.textOnlyIfMissing = false});

  @override
  Widget build(BuildContext context) => FutureBuilder<Set<String>>(
        future: ArtIndex.load(),
        builder: (c, snap) {
          if (snap.data == null) return const SizedBox.shrink();
          final present = [for (final f in files) if (snap.data!.contains(f.$1)) f];
          if (present.isEmpty && !(always && textOnlyIfMissing)) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(color: Colors.white60, fontSize: 13)),
                  const SizedBox(height: 8),
                  for (final f in present) ...[
                    if (present.length > 1) Text(f.$2, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                    GestureDetector(
                      onTap: () => showZoom(context, f.$1, f.$2),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset('assets/art/${f.$1}', fit: BoxFit.contain, width: double.infinity, cacheWidth: 1200, filterQuality: FilterQuality.medium),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(note, style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.35)),
                ]),
              ),
            ),
          );
        },
      );
}

class ConMapCard extends StatelessWidget {
  final ConInfo c;
  const ConMapCard(this.c, {super.key});
  static Map<String, dynamic>? _cache;
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _cache != null ? Future.value(_cache) : rootBundle.loadString('assets/dati/costellazioni_mappe.json').then((s) => _cache = jsonDecode(s) as Map<String, dynamic>),
        builder: (ctx, snap) {
          final map = snap.data?[c.id] as Map<String, dynamic>?;
          if (map == null) return const SizedBox.shrink();
          final r = (map['r'] as num).toDouble();
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Mappa', style: TextStyle(color: Colors.white60, fontSize: 13)),
                  const SizedBox(height: 8),
                  AspectRatio(aspectRatio: 1, child: CustomPaint(painter: ChartPainter(map, fieldOverride: r * 2 * 1.08, labelMax: 6.0))),
                  const SizedBox(height: 6),
                  if (map['area'] != null) Text('Estensione: ${(map['area'] as num).toStringAsFixed(1).replaceAll('.', ',')} gradi quadrati · stelle fino a mag 6: ${map['n6']}', style: const TextStyle(fontSize: 12)),
                  const Text('Nord in alto, est a sinistra, come nel cielo. Linea dorata: confine ufficiale IAU. Linee azzurre: figura.', style: TextStyle(color: Colors.white54, fontSize: 11)),
                ]),
              ),
            ),
          );
        },
      );
}

class ConArtCards extends StatelessWidget {
  final ConInfo c;
  const ConArtCards(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    final ser = c.id == 'Ser';
    List<(String, String)> parts(String pre, String ext) => ser
        ? [('${pre}_Ser.$ext', '${c.italian} · Caput (la testa)'), ('${pre}_Ser2.$ext', '${c.italian} · Cauda (la coda)')]
        : [('${pre}_${c.id}.$ext', c.italian)];
    return Column(children: [
      ArtCard(
        title: 'Carta ufficiale IAU',
        files: parts('iau', 'jpg'),
        note: 'Carta della costellazione con i confini ufficiali IAU (tratteggiati), le figure, le coordinate e le stelle fino alla magnitudine 6 circa. Toccare per ingrandire. Credito: IAU e Sky & Telescope (Roger Sinnott, Rick Fienberg); figure di Alan MacRobert; distribuite da NSF NOIRLab, licenza CC BY 4.0.',
      ),
      ArtCard(
        title: 'Fotografia del cielo',
        files: parts('foto', 'jpg'),
        note: 'Il cielo della costellazione come appare in una fotografia a grande campo. Credito: E. Slawik/NOIRLab/NSF/AURA/M. Zamani, licenza CC BY 4.0, dal progetto 88 Constellations di NSF NOIRLab.',
      ),
      ArtCard(
        title: 'Fotografia con confini e figure',
        files: parts('fotoe', 'jpg'),
        note: 'La stessa fotografia con i nomi delle costellazioni, i confini IAU (grigi) e le figure (verdi). Fotografia: E. Slawik/NOIRLab/NSF/AURA/M. Zamani; annotazioni: IAU e Sky & Telescope. CC BY 4.0.',
      ),
      ArtCard(
        title: 'Carta dettagliata',
        files: [('guida_${c.id}.jpg', c.italian)],
        note: 'Porzione della carta con stelle doppie (sigle blu), variabili (rosse) ed entrambe (fucsia), fino alla magnitudine 7. Roberto Mura, «Guida alle costellazioni – Carte delle stelle doppie e variabili» (2019), licenza CC BY-SA 4.0.',
      ),
      ArtCard(
        title: 'Tavola di Bayer',
        files: [('bayer_${c.id}.jpg', 'Bayer · ${c.italian}')],
        note: 'Johann Bayer, Uranometria (Augusta, 1603; alcune tavole dall\'edizione del 1624). Le lettere greche indicano le stelle: è l\'origine delle designazioni ancora usate oggi.',
      ),
    ]);
  }
}

/// Tavole storiche: Hevelius colorate (1690) e Jamieson (1822).
class HistoricCards extends StatelessWidget {
  final String id, name;
  final bool ancient;
  const HistoricCards({super.key, required this.id, required this.name, this.ancient = false});
  static Map<String, dynamic>? _cache;
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _cache != null ? Future.value(_cache) : rootBundle.loadString('assets/dati/tavole_storiche.json').then((s) => _cache = jsonDecode(s) as Map<String, dynamic>),
        builder: (ctx, snap) {
          final d = snap.data;
          if (d == null) return const SizedBox.shrink();
          final hev = ancient ? null : (d['hevelius'] as Map)[id] as List?;
          final jam = (ancient ? (d['jamiesonAncient'] as Map)[id] : (d['jamieson'] as Map)[id]) as int?;
          return Column(children: [
            if (hev != null)
              ArtCard(
                title: 'Hevelius, tavola colorata',
                files: [('hevelius_${hev[0]}.jpg', 'Hevelius · $name')],
                note: 'Johannes Hevelius, «Firmamentum Sobiescianum» (Danzica, 1690), tavola «${hev[1]}». Il cielo è visto dall\'esterno, come su un globo: la figura appare speculare rispetto al cielo reale.',
              ),
            if (jam != null)
              ArtCard(
                title: 'Jamieson, tavola $jam',
                files: [('jamieson_$jam.jpg', 'Jamieson · tavola $jam')],
                note: 'Alexander Jamieson, «A Celestial Atlas» (Londra, 1822), tavola $jam. La tavola comprende anche le costellazioni vicine.',
              ),
          ]);
        },
      );
}
