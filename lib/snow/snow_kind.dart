/// A sort of snow: how it looks, and how it gives way to a finger.
enum SnowKind {
  /// Dry and deep. It slumps softly and dusts away.
  powder(
    title: 'برف پودری',
    depth: 0.44,
    slope: 0.045,
    wall: 0.45,
    heaped: 0.5,
    lumps: 0.95,
    left: 0.05,
    grain: 0.3,
    glitter: 0.75,
    opacity: 20,
    wetness: 0,
    dust: 1,
    crumbs: 0.35,
    clumps: 0,
    ice: 0,
  ),

  /// Heavy and sticky. It piles up in lumps, which then slide down the glass.
  wet(
    title: 'برف آبدار',
    depth: 0.5,
    slope: 0.13,
    wall: 0.22,
    heaped: 0.8,
    lumps: 1.5,
    left: 0.02,
    grain: 0.3,
    glitter: 0.3,
    opacity: 13,
    wetness: 1,
    dust: 0.05,
    crumbs: 0.45,
    clumps: 1,
    ice: 0,
  ),

  /// A thin hard crust. It is scraped off in splinters.
  icy(
    title: 'برف یخی',
    depth: 0.2,
    slope: 0.16,
    wall: 0.12,
    heaped: 0.3,
    lumps: 1.9,
    left: 0.055,
    grain: 0.75,
    glitter: 1.3,
    opacity: 17,
    wetness: 0.25,
    dust: 0.3,
    crumbs: 1,
    clumps: 0,
    ice: 1,
  );

  const SnowKind({
    required this.title,
    required this.depth,
    required this.slope,
    required this.wall,
    required this.heaped,
    required this.lumps,
    required this.left,
    required this.grain,
    required this.glitter,
    required this.opacity,
    required this.wetness,
    required this.dust,
    required this.crumbs,
    required this.clumps,
    required this.ice,
  });

  /// In Persian, for the user.
  final String title;

  /// How thick it lies at first, where 1 is the most there can be.
  final double depth;

  /// How much higher than its neighbour a cell may be before snow slides.
  final double slope;

  /// How much of the finger's radius the side of a wiped line takes.
  final double wall;

  /// How much of what is wiped away piles up beside the line.
  final double heaped;

  /// How uneven the piles are.
  final double lumps;

  /// How thick the traces are that stay on the glass.
  final double left;

  /// Roughness, glitter, opacity and wet glass, for `shaders/snow.frag`.
  final double grain, glitter, opacity, wetness;

  /// How much fine dust, crumbs and sliding clumps come off.
  final double dust, crumbs, clumps;

  /// How much of it is ice, 0 to 1.
  final double ice;
}
