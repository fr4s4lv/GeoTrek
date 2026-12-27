class UnitDef {
  final String id, name, symbol;
  final double Function(double) toBase;
  final double Function(double) fromBase;

  UnitDef(this.id, this.name, this.symbol, num factor, {num offset = 0})
      : toBase = ((double v) => v * factor + offset),
        fromBase = ((double v) => (v - offset) / factor);

  UnitDef.custom(this.id, this.name, this.symbol, this.toBase, this.fromBase);
}

class UnitCategory {
  final String id, title, defaultFrom;
  final List<UnitDef> units;
  UnitCategory(this.id, this.title, this.defaultFrom, this.units);
}
