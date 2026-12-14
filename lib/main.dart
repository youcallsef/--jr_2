// =============================================================================
//  حرب المدينة 3D  ·  Harb City War 3D
//  لعبة ثلاثية الأبعاد مكتوبة بالكامل بـ Dart من غير أي محرك أو مكتبة خارجية.
//
//  How it works (كل حاجة من الصفر):
//   1) العالم إحداثياته: X يمين، Y فوق، Z قدام. الأرض على y = 0.
//   2) الكاميرا بتحسب 3 متجهات (right / up / forward)، وبنحوّل أي نقطة في العالم
//      لمساحة الكاميرا بالضرب النقطي، وبعدها بنسقطها على الشاشة بقسمة المنظور.
//   3) كل وش (face) بيتقص على مستوى القريب (near plane) ثم بيترسم Polygon.
//   4) كل الأشكال بتترتب من الأبعد للأقرب (painter's algorithm) وبتترسم بـ
//      CustomPainter على Canvas عادي، بإضاءة ثابتة (flat shading) وضباب بالمسافة.
//
//  التشغيل: حط الملف في lib/main.dart وبعدين flutter run (الشاشة بالعرض).
// =============================================================================

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const HarbApp());
}

class HarbApp extends StatelessWidget {
  const HarbApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(color: Color(0xFF05070C), child: GamePage()),
    );
  }
}

// =============================================================================
//  1) أدوات ألوان — بنشتغل بأرقام ARGB وبنحوّلها لـ Color وقت الرسم بس،
//     عشان الحسابات تفضل سريعة ورخيصة.
// =============================================================================

int argb(int a, int r, int g, int b) =>
    ((a & 0xFF) << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF);

int redOf(int c) => (c >> 16) & 0xFF;
int greenOf(int c) => (c >> 8) & 0xFF;
int blueOf(int c) => c & 0xFF;

int _clamp255(num v) => v < 0 ? 0 : (v > 255 ? 255 : v.toInt());

/// يضرب لون في معامل إضاءة (0 = أسود، 1 = زي ما هو).
int shade(int color, double k) {
  final int a = (color >> 24) & 0xFF;
  return argb(a, _clamp255(redOf(color) * k), _clamp255(greenOf(color) * k),
      _clamp255(blueOf(color) * k));
}

/// يمزج لونين بنسبة t (0 = a، 1 = b).
int mixColor(int a, int b, double t) {
  final double k = t < 0 ? 0 : (t > 1 ? 1 : t);
  return argb(
    _clamp255(((a >> 24) & 0xFF) * (1 - k) + ((b >> 24) & 0xFF) * k),
    _clamp255(redOf(a) * (1 - k) + redOf(b) * k),
    _clamp255(greenOf(a) * (1 - k) + greenOf(b) * k),
    _clamp255(blueOf(a) * (1 - k) + blueOf(b) * k),
  );
}

/// لوحة ألوان اللعبة.
class Pal {
  static const int skyTop = 0xFF0A1526;
  static const int skyMid = 0xFF2C4257;
  static const int skyLow = 0xFF8A9BAA;
  static const int fog = 0xFF7C8FA3;

  static const int asphalt = 0xFF3B3F46;
  static const int asphaltAlt = 0xFF43474F;
  static const int line = 0xFFB9BFC6;
  static const int sidewalk = 0xFF8E9099;
  static const int sidewalkTop = 0xFF9EA1A9;
  static const int plot = 0xFF6F6A63;

  static const int waterDeep = 0xFF1E4F6B;
  static const int water = 0xFF2E7EA0;
  static const int waterHi = 0xFF6FC0D8;
  static const int stone = 0xFF8A8175;

  static const int bridgeDeck = 0xFF6E7078;
  static const int bridgeRail = 0xFFB9B4A6;

  static const int playerBody = 0xFF3E7D3A;
  static const int playerHead = 0xFFD9A97C;
  static const int playerGun = 0xFF23262B;

  static const int enemyBody = 0xFF8E2B2B;
  static const int enemyHead = 0xFFC98C63;
  static const int enemyElite = 0xFF5C1B5C;

  static const int pedA = 0xFF4C6FA8;
  static const int pedB = 0xFFB06A3B;
  static const int pedC = 0xFF4FA08B;
  static const int pedD = 0xFF9C4F8E;
  static const int pedSkin = 0xFFD3A277;

  static const int treeTrunk = 0xFF5B4632;
  static const int treeLeaf = 0xFF2F6B3A;
  static const int treeLeafHi = 0xFF3E8A49;
  static const int lampPole = 0xFF2E3238;
  static const int lampGlow = 0xFFFFE6A8;

  static const int hudPanel = 0xCC0B1017;
  static const int hudStroke = 0xFF3A4756;
  static const int hudText = 0xFFEAF2F8;
  static const int hudDim = 0xFF9FB0BF;
  static const int accent = 0xFF57D1A3;
  static const int danger = 0xFFE0574B;
  static const int fireBtn = 0xFFD2564A;
  static const int bombBtn = 0xFFC9913B;
  static const int reloadBtn = 0xFF3D7BB5;

  static const int explosion = 0xFFFFC05A;
  static const int explosionCore = 0xFFFFF0C0;
  static const int bulletPlayer = 0xFFFFE066;
  static const int bulletEnemy = 0xFFFF8A6B;
  static const int blood = 0xFF6E1A18;
}

// =============================================================================
//  2) رياضيات بسيطة: متجه ثلاثي الأبعاد.
// =============================================================================

class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  static const Vec3 zero = Vec3(0, 0, 0);
  static const Vec3 upAxis = Vec3(0, 1, 0);

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  Vec3 cross(Vec3 o) =>
      Vec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final double l = length;
    if (l < 1e-9) return zero;
    return Vec3(x / l, y / l, z / l);
  }

  Vec3 withY(double ny) => Vec3(x, ny, z);

  double distanceTo(Vec3 o) => (this - o).length;

  @override
  String toString() => 'Vec3($x, $y, $z)';
}

/// اتجاه أفقي من زاوية (0 = +Z، موجبة = ناحية +X).
Vec3 dirFromAngle(double a) => Vec3(math.sin(a), 0, math.cos(a));

/// الزاوية المقابلة لاتجاه أفقي.
double angleOf(double dx, double dz) => math.atan2(dx, dz);

/// يرجّع الفرق بين زاويتين في المدى [-pi, pi].
double angleDelta(double from, double to) {
  double d = to - from;
  while (d > math.pi) {
    d -= math.pi * 2;
  }
  while (d < -math.pi) {
    d += math.pi * 2;
  }
  return d;
}

double clampD(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);

// =============================================================================
//  3) الكاميرا: موقع + اتجاه، وبتحوّل نقطة من العالم لمساحة الكاميرا.
// =============================================================================

class Camera {
  Vec3 pos = const Vec3(0, 5, -10);
  Vec3 forward = const Vec3(0, 0, 1);
  Vec3 right = const Vec3(1, 0, 0);
  Vec3 up = const Vec3(0, 1, 0);

  /// البُعد البؤري بالبكسل (من زاوية الرؤية الرأسية).
  double focal = 360;
  double screenW = 900;
  double screenH = 430;
  double near = 0.28;

  /// يضبط الكاميرا: مكان + نقطة النظر + زاوية الرؤية الرأسية بالدرجات.
  void lookAt({
    required Vec3 eye,
    required Vec3 target,
    required Size size,
    double fovYDeg = 62,
  }) {
    pos = eye;
    forward = (target - eye).normalized();
    right = Vec3.upAxis.cross(forward).normalized();
    if (right.length < 0.5) {
      right = const Vec3(1, 0, 0);
    }
    up = forward.cross(right).normalized();
    screenW = size.width;
    screenH = size.height;
    final double fovY = fovYDeg * math.pi / 180.0;
    focal = (screenH * 0.5) / math.tan(fovY * 0.5);
  }

  /// نقطة من العالم لمساحة الكاميرا (x يمين، y فوق، z عمق للأمام).
  Vec3 toView(Vec3 p) {
    final Vec3 d = p - pos;
    return Vec3(d.dot(right), d.dot(up), d.dot(forward));
  }
}

// =============================================================================
//  4) Scene: بيجمع كل الأوشوش المرسومة ويرتّبها من الأبعد للأقرب.
// =============================================================================

class Poly {
  Poly(this.points, this.color, this.depth);

  final List<Offset> points;
  final int color;
  final double depth;
}

class Scene {
  final List<Poly> polys = <Poly>[];
  final Camera cam = Camera();

  /// الحد الأقصى لإحداثيات الشاشة (بنقصّ عندها عشان الأرقام تفضل معقولة).
  static const double _limit = 6000;

  void begin(Camera camera) {
    polys.clear();
    cam.pos = camera.pos;
    cam.forward = camera.forward;
    cam.right = camera.right;
    cam.up = camera.up;
    cam.focal = camera.focal;
    cam.screenW = camera.screenW;
    cam.screenH = camera.screenH;
  }

  /// يضيف وش ثلاثي/رباعي من إحداثيات العالم.
  /// [normal] اتجاه الوش للخارج (للإضاءة وقص الأوشوش الخلفية).
  void face(List<Vec3> verts, int color, {Vec3? normal, bool cull = true}) {
    if (verts.length < 3) return;

    Vec3 n = normal ?? const Vec3(0, 1, 0);
    Vec3 center = Vec3.zero;
    for (final Vec3 v in verts) {
      center = center + v;
    }
    center = center * (1.0 / verts.length);

    if (normal == null) {
      n = (verts[1] - verts[0]).cross(verts[2] - verts[0]).normalized();
    }
    if (cull && n.dot(center - cam.pos) >= 0) return;

    // تحويل لمساحة الكاميرا
    final List<Vec3> view = <Vec3>[];
    for (final Vec3 v in verts) {
      view.add(cam.toView(v));
    }

    // قص على مستوى القريب
    final List<Vec3> clipped = _clipNear(view);
    if (clipped.length < 3) return;

    // إسقاط على الشاشة
    final List<Offset> pts = <Offset>[];
    double depthSum = 0;
    for (final Vec3 v in clipped) {
      final double invZ = 1.0 / v.z;
      double sx = cam.screenW * 0.5 + v.x * cam.focal * invZ;
      double sy = cam.screenH * 0.5 - v.y * cam.focal * invZ;
      if (sx < -_limit) sx = -_limit;
      if (sx > _limit) sx = _limit;
      if (sy < -_limit) sy = -_limit;
      if (sy > _limit) sy = _limit;
      pts.add(Offset(sx, sy));
      depthSum += v.z;
    }
    if (pts.length < 3) return;
    polys.add(Poly(pts, color, depthSum / clipped.length));
  }

  List<Vec3> _clipNear(List<Vec3> view) {
    final int n = view.length;
    bool allIn = true;
    bool allOut = true;
    for (int i = 0; i < n; i++) {
      if (view[i].z >= cam.near) {
        allOut = false;
      } else {
        allIn = false;
      }
    }
    if (allIn) return view;
    if (allOut) return const <Vec3>[];

    final List<Vec3> out = <Vec3>[];
    for (int i = 0; i < n; i++) {
      final Vec3 a = view[i];
      final Vec3 b = view[(i + 1) % n];
      final bool aIn = a.z >= cam.near;
      final bool bIn = b.z >= cam.near;
      if (aIn) out.add(a);
      if (aIn != bIn) {
        final double t = (cam.near - a.z) / (b.z - a.z);
        out.add(Vec3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, cam.near));
      }
    }
    return out;
  }

  /// يرتّب ويرسم كل حاجة.
  void draw(Canvas canvas) {
    polys.sort((Poly a, Poly b) => b.depth.compareTo(a.depth));
    final Paint paint = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.fill;
    final Path path = Path();
    for (final Poly p in polys) {
      path.reset();
      final Offset first = p.points[0];
      path.moveTo(first.dx, first.dy);
      for (int i = 1; i < p.points.length; i++) {
        path.lineTo(p.points[i].dx, p.points[i].dy);
      }
      path.close();
      paint.color = Color(p.color);
      canvas.drawPath(path, paint);
    }
  }
}

// =============================================================================
//  5) المدينة: بلوكات وشوارع ونهر وكباري.
//     كل المقاسات بالمتر. المستوى الأرضي y = 0، مية النهر تحت الأرض بـ 1.2.
// =============================================================================

class Building {
  Building({
    required this.rect,
    required this.blockIx,
    required this.blockIz,
    required this.height,
    required this.topColor,
    required this.faceXColor,
    required this.faceNegXColor,
    required this.faceZColor,
    required this.faceNegZColor,
    required this.windowColor,
    required this.hasRoofProp,
    required this.roofPropColor,
  });

  /// مساحة المبنى في المستوى الأفقي: dx = X، dy = Z.
  final Rect rect;
  final int blockIx;
  final int blockIz;
  final double height;
  final int topColor;
  final int faceXColor;
  final int faceNegXColor;
  final int faceZColor;
  final int faceNegZColor;
  final int windowColor;
  final bool hasRoofProp;
  final int roofPropColor;

  Vec3 get center =>
      Vec3(rect.center.dx, height * 0.5, rect.center.dy);
}

class Prop {
  Prop(this.pos, this.kind, this.color, this.scale);

  /// 0 = عمود نور، 1 = شجرة، 2 = صندوق/حاجز.
  final Vec3 pos;
  final int kind;
  final int color;
  final double scale;
}

class World {
  World() {
    _generate();
  }

  static const int cols = 10;
  static const int rows = 10;
  static const double blockSize = 26;
  static const double streetWidth = 8;
  static const double cell = blockSize + streetWidth;
  static const int riverRow = 5;
  static const double sidewalkHeight = 0.18;
  static const double waterLevel = -1.2;

  /// مقاس الخريطة الكلي (مربع).
  static const double size = cols * cell + streetWidth;

  /// حدود النهر على محور Z.
  static const double riverZ0 = riverRow * cell;
  static const double riverZ1 = riverZ0 + blockSize + streetWidth * 2;

  final List<Building> buildings = <Building>[];
  final List<Prop> props = <Prop>[];
  final List<Rect> bridges = <Rect>[];
  final Map<int, List<Building>> _buckets = <int, List<Building>>{};

  /// بداية بلوك على المحورين.
  static double blockStart(int index) => streetWidth + index * cell;

  static double streetCenter(int index) => index * cell + streetWidth * 0.5;

  static int indexAt(double v) => ((v - streetWidth) / cell).floor();

  bool insideBounds(double x, double z) =>
      x > 0.8 && z > 0.8 && x < size - 0.8 && z < size - 0.8;

  bool isBridgeAt(double x, double z) {
    for (final Rect b in bridges) {
      if (x >= b.left && x <= b.right && z >= b.top && z <= b.bottom) {
        return true;
      }
    }
    return false;
  }

  bool isWater(double x, double z) =>
      z > riverZ0 && z < riverZ1 && !isBridgeAt(x, z);

  /// هل المكان مسدود لدايرة نصف قطرها [r]؟
  bool blocked(double x, double z, double r) {
    if (!insideBounds(x, z)) return true;
    if (isWater(x, z)) return true;
    for (final Building b in buildingsNear(x, z)) {
      if (b.rect.inflate(r * 0.85).contains(Offset(x, z))) return true;
    }
    return false;
  }

  /// المباني القريبة (بترجع بلوكات الجوار الـ 3×3 بس).
  List<Building> buildingsNear(double x, double z) {
    final int ix = indexAt(x);
    final int iz = indexAt(z);
    final List<Building> out = <Building>[];
    for (int dz = -1; dz <= 1; dz++) {
      for (int dx = -1; dx <= 1; dx++) {
        final List<Building>? list = _buckets[(iz + dz) * 100 + (ix + dx)];
        if (list != null) out.addAll(list);
      }
    }
    return out;
  }

  /// نقطة عشوائية على أرض ماشي عليها (مش مية ومش جوه مبنى).
  Vec3 randomWalkable(math.Random rnd, Vec3 near, double minDist, double maxDist) {
    for (int attempt = 0; attempt < 40; attempt++) {
      final double a = rnd.nextDouble() * math.pi * 2;
      final double d = minDist + rnd.nextDouble() * (maxDist - minDist);
      final double x = near.x + math.cos(a) * d;
      final double z = near.z + math.sin(a) * d;
      if (!blocked(x, z, 0.7)) return Vec3(x, 0, z);
    }
    // لو فشل: نرجّع أقرب شارع.
    return Vec3(
      clampD(near.x, streetWidth, size - streetWidth),
      0,
      clampD(near.z, streetWidth, size - streetWidth),
    );
  }

  /// يحرّك دايرة (اللاعب/العدو) مع منع الدخول في المباني والمية.
  /// بنحرّك المحورين لوحدهم عشان الجسم يزحلق على الحيط بدل ما يقف.
  Vec3 moveCircle(Vec3 pos, Vec3 delta, double radius) {
    double x = pos.x;
    double z = pos.z;
    if (!blocked(x + delta.x, z, radius)) x += delta.x;
    if (!blocked(x, z + delta.z, radius)) z += delta.z;
    return Vec3(x, pos.y, z);
  }

  void _generate() {
    final math.Random rnd = math.Random(20260715);

    // الكباري: كل شارع رأسي فردي بيعدّي النهر.
    for (int j = 1; j < cols; j += 2) {
      bridges.add(Rect.fromLTWH(
        j * cell,
        riverZ0,
        streetWidth,
        riverZ1 - riverZ0,
      ));
    }

    for (int iz = 0; iz < rows; iz++) {
      for (int ix = 0; ix < cols; ix++) {
        if (iz == riverRow) continue; // صف النهر
        final double x0 = blockStart(ix);
        final double z0 = blockStart(iz);
        final Rect area = Rect.fromLTWH(x0, z0, blockSize, blockSize);
        final List<Rect> lots = _splitBlock(
          area.deflate(3.0),
          rnd,
          area.deflate(3.0).width > 13 ? 2 : 1,
        );
        for (final Rect lot in lots) {
          final Rect foot = lot.deflate(rnd.nextDouble() * 1.1);
          if (foot.width < 3 || foot.height < 3) continue;
          final double distToCenter =
              (Offset(foot.center.dx, foot.center.dy) - const Offset(174, 174))
                  .distance;
          final double base = 9 + rnd.nextDouble() * 10;
          final double height =
              clampD(base + (60 - distToCenter) * 0.22 + rnd.nextDouble() * 8, 7, 40);
          final int baseColor = _pickBuildingColor(rnd);
          final Building b = Building(
            rect: foot,
            blockIx: ix,
            blockIz: iz,
            height: height,
            topColor: shade(baseColor, 1.16),
            faceXColor: shade(baseColor, 0.78),
            faceNegXColor: shade(baseColor, 1.02),
            faceZColor: shade(baseColor, 0.68),
            faceNegZColor: shade(baseColor, 0.94),
            windowColor: rnd.nextDouble() < 0.5 ? 0xFF9FC2D2 : 0xFFFFD79A,
            hasRoofProp: rnd.nextDouble() < 0.55,
            roofPropColor: shade(baseColor, 0.55),
          );
          buildings.add(b);
          _buckets
              .putIfAbsent(iz * 100 + ix, () => <Building>[])
              .add(b);
        }

        // أعمدة نور وشجر على الرصيف.
        _addProps(area, rnd);
      }
    }
  }

  void _addProps(Rect area, math.Random rnd) {
    // عمود نور عند كل ركن من البلوك.
    final List<Offset> corners = <Offset>[
      area.topLeft + const Offset(1.2, 1.2),
      area.topRight + const Offset(-1.2, 1.2),
      area.bottomLeft + const Offset(1.2, -1.2),
      area.bottomRight + const Offset(-1.2, -1.2),
    ];
    for (final Offset c in corners) {
      if (rnd.nextDouble() < 0.75) {
        props.add(Prop(Vec3(c.dx, 0, c.dy), 0, Pal.lampPole, 1));
      }
    }
    // شجر على طول الحواف.
    final int trees = 1 + rnd.nextInt(3);
    for (int i = 0; i < trees; i++) {
      final double t = 4 + rnd.nextDouble() * (blockSize - 8);
      final bool onX = rnd.nextDouble() < 0.5;
      final Offset p = onX
          ? Offset(area.left + t, area.top + (rnd.nextDouble() < 0.5 ? 1.1 : blockSize - 1.1))
          : Offset(area.left + (rnd.nextDouble() < 0.5 ? 1.1 : blockSize - 1.1), area.top + t);
      props.add(Prop(Vec3(p.dx, 0, p.dy), 1, Pal.treeLeaf, 0.85 + rnd.nextDouble() * 0.5));
    }
    // صناديق/حواجز قليلة.
    if (rnd.nextDouble() < 0.35) {
      final Offset p = Offset(
        area.left + 2 + rnd.nextDouble() * (blockSize - 4),
        area.top + 2 + rnd.nextDouble() * (blockSize - 4),
      );
      props.add(Prop(Vec3(p.dx, 0, p.dy), 2, shade(Pal.plot, 0.8), 1));
    }
  }

  /// تقسيم مساحة البلوك لعدد قطع (1 لـ 3 قطع) بطريقة عشوائية بسيطة.
  List<Rect> _splitBlock(Rect r, math.Random rnd, int depth) {
    if (depth <= 0) return <Rect>[r];
    final bool vertical = r.width >= r.height ? true : rnd.nextDouble() < 0.4;
    final double t = 0.35 + rnd.nextDouble() * 0.3;
    if (vertical) {
      final double cut = r.left + r.width * t;
      return <Rect>[
        ..._splitBlock(Rect.fromLTRB(r.left, r.top, cut, r.bottom), rnd, depth - 1),
        ..._splitBlock(Rect.fromLTRB(cut, r.top, r.right, r.bottom), rnd, depth - 1),
      ];
    }
    final double cut = r.top + r.height * t;
    return <Rect>[
      ..._splitBlock(Rect.fromLTRB(r.left, r.top, r.right, cut), rnd, depth - 1),
      ..._splitBlock(Rect.fromLTRB(r.left, cut, r.right, r.bottom), rnd, depth - 1),
    ];
  }

  static const List<int> _buildingPalette = <int>[
    0xFFB8B2A6, 0xFFA9A2A0, 0xFFC2B49B, 0xFF9FA9AE, 0xFFB0A08C,
    0xFF8E9AA4, 0xFFC8BFAF, 0xFFA79C92, 0xFF9AA6A0, 0xFFBFB3A0,
    0xFF8F8B86, 0xFFC9A98A,
  ];

  int _pickBuildingColor(math.Random rnd) =>
      _buildingPalette[rnd.nextInt(_buildingPalette.length)];
}

// =============================================================================
//  6) الكيانات: اللاعب، الأعداء، الرصاص، القنابل، الانفجارات، الناس، العربيات.
// =============================================================================

enum GamePhase { playing, gameOver }

class Player {
  Vec3 pos = const Vec3(174, 0, 174);
  double facing = 0;
  double health = maxHealth;
  int ammo = magSize;
  int bombs = 3;
  double fireTimer = 0;
  double reloadTimer = 0;
  double walkPhase = 0;
  double hitFlash = 0;
  double invuln = 0;

  static const double maxHealth = 100;
  static const int magSize = 30;
  static const double radius = 0.42;

  bool get reloading => reloadTimer > 0;
}

class Enemy {
  Enemy({required this.pos, required this.kind, this.health = 0});

  Vec3 pos;
  int kind; // 0 = عادي، 1 = ثقيل
  double health;
  double facing = 0;
  double fireTimer = 0;
  double walkPhase = 0;
  double hitFlash = 0;
  double strafeDir = 1;
  double strafeTimer = 0;
  bool alive = true;

  double get radius => kind == 1 ? 0.55 : 0.42;
  double get maxHealth => kind == 1 ? 95 : 40;

  void init() {
    health = maxHealth;
    fireTimer = 0.6 + math.Random().nextDouble() * 1.2;
  }
}

class Bullet {
  Bullet({
    required this.pos,
    required this.vel,
    required this.fromPlayer,
    required this.damage,
  });

  Vec3 pos;
  Vec3 vel;
  bool fromPlayer;
  double damage;
  double life = 2.2;
  bool alive = true;
}

class Bomb {
  Bomb({required this.pos, required this.vel});

  Vec3 pos;
  Vec3 vel;
  double fuse = 1.35;
  bool alive = true;
}

class Boom {
  Boom(this.pos, this.radius, this.maxLife);

  Vec3 pos;
  double radius;
  double life = 0;
  double maxLife;

  double get t => (life / maxLife).clamp(0.0, 1.0);
}

class Particle {
  Particle(this.pos, this.vel, this.color, this.life, this.size);

  Vec3 pos;
  Vec3 vel;
  int color;
  double life;
  double maxLife = 1;
  double size;
}

class Decal {
  Decal(this.pos, this.radius, this.color);

  final Vec3 pos;
  final double radius;
  final int color;
}

/// شخص ماشي على رصيف بلوك معيّن (بيلف حوالين البلوك).
class Ped {
  Ped({
    required this.area,
    required this.t,
    required this.speed,
    required this.dir,
    required this.color,
  }) {
    pos = positionAt(t);
  }

  /// البلوك اللي بيلف حواليه (مقلّل بـ 1.5 عشان يمشي على الرصيف).
  final Rect area;
  double t;
  double speed;
  int dir; // 1 أو -1
  int color;
  double phase = 0;
  Vec3 pos = Vec3.zero;

  double get perimeter => (area.width + area.height) * 2;

  Vec3 positionAt(double value) {
    final double w = area.width;
    final double h = area.height;
    final double p = perimeter;
    double v = value % p;
    if (v < 0) v += p;
    if (v < w) return Vec3(area.left + v, 0, area.top);
    v -= w;
    if (v < h) return Vec3(area.right, 0, area.top + v);
    v -= h;
    if (v < w) return Vec3(area.right - v, 0, area.bottom);
    v -= w;
    return Vec3(area.left, 0, area.bottom - v);
  }

  double get facing {
    final Vec3 a = positionAt(t);
    final Vec3 b = positionAt(t + 0.6 * dir);
    return angleOf(b.x - a.x, b.z - a.z);
  }
}

/// عربية بتسوق من تقاطع لتقاطع، وبتلف عشوائي في التقاطعات.
class Car {
  Car({required this.pos, required this.color, required this.maxSpeed});

  Vec3 pos;
  int color;
  double maxSpeed;
  double speed = 0;
  int nodeI = 0;
  int nodeJ = 0;
  Vec3 target = Vec3.zero;
  double wheelPhase = 0;
  double facing = 0;
  double wait = 0;
  bool alive = true;
}

// =============================================================================
//  7) منطق اللعبة: كل الحالة، التحديث، الموجات، والمدخلات.
// =============================================================================

class Game extends ChangeNotifier {
  Game() : world = World() {
    restart();
  }

  final World world;
  final math.Random rnd = math.Random();

  final Player player = Player();
  final List<Enemy> enemies = <Enemy>[];
  final List<Bullet> bullets = <Bullet>[];
  final List<Bomb> bombs = <Bomb>[];
  final List<Boom> booms = <Boom>[];
  final List<Particle> particles = <Particle>[];
  final List<Ped> peds = <Ped>[];
  final List<Car> cars = <Car>[];
  final List<Decal> decals = <Decal>[];

  GamePhase phase = GamePhase.playing;
  int score = 0;
  int wave = 1;
  int kills = 0;
  double time = 0;

  int pendingSpawns = 0;
  double spawnTimer = 0;
  double waveGap = 0;

  double camYaw = 0;
  double camShake = 0;
  double damageFlash = 0;
  double hitMarker = 0;

  /// 0 = جودة عالية، 1 = متوسطة، 2 = خفيفة (بتتغيّر أوتوماتيك حسب الأداء).
  int quality = 0;

  double _perfAccum = 0;
  int _perfFrames = 0;
  double _goodStreak = 0;

  // ------- المدخلات -------
  Offset moveInput = Offset.zero;
  bool firing = false;
  bool tapWalking = false;
  Vec3? tapTarget;

  bool get isOver => phase == GamePhase.gameOver;

  int get enemiesLeft => enemies.length + pendingSpawns;

  // ------- إعادة البدء -------
  void restart() {
    enemies.clear();
    bullets.clear();
    bombs.clear();
    booms.clear();
    particles.clear();
    decals.clear();

    player.pos = Vec3(World.streetCenter(5), 0, World.streetCenter(4));
    player.facing = 0;
    player.health = Player.maxHealth;
    player.ammo = Player.magSize;
    player.bombs = 3;
    player.fireTimer = 0;
    player.reloadTimer = 0;
    player.hitFlash = 0;
    player.invuln = 0;
    player.walkPhase = 0;

    score = 0;
    wave = 1;
    kills = 0;
    time = 0;
    waveGap = 0;
    camYaw = 0;
    camShake = 0;
    damageFlash = 0;
    hitMarker = 0;
    moveInput = Offset.zero;
    firing = false;
    tapWalking = false;
    tapTarget = null;
    phase = GamePhase.playing;
    quality = 0;

    _spawnCrowd();
    _beginWave();
    notifyListeners();
  }

  void _spawnCrowd() {
    peds.clear();
    cars.clear();

    // ناس ماشية على أرصفة البلوكات.
    for (int iz = 0; iz < World.rows; iz++) {
      for (int ix = 0; ix < World.cols; ix++) {
        if (iz == World.riverRow) continue;
        final Rect area = Rect.fromLTWH(
          World.blockStart(ix),
          World.blockStart(iz),
          World.blockSize,
          World.blockSize,
        ).deflate(1.6);
        final int count = 1 + (rnd.nextDouble() < 0.55 ? 1 : 0);
        for (int i = 0; i < count; i++) {
          final List<int> colors = <int>[
            Pal.pedA,
            Pal.pedB,
            Pal.pedC,
            Pal.pedD,
          ];
          peds.add(Ped(
            area: area,
            t: rnd.nextDouble() * (area.width + area.height) * 2,
            speed: 1.1 + rnd.nextDouble() * 0.8,
            dir: rnd.nextDouble() < 0.5 ? 1 : -1,
            color: colors[rnd.nextInt(colors.length)],
          ));
        }
      }
    }

    // عربيات على الشوارع.
    for (int i = 0; i < 16; i++) {
      _spawnCar();
    }
  }

  static const List<int> _carColors = <int>[
    0xFFC74B4B, 0xFF3F72AF, 0xFFE0C36B, 0xFF5E8C61, 0xFFB0B4BA,
    0xFF8E5BB5, 0xFFD97B33, 0xFF2F3B4C, 0xFFE2E4E8, 0xFF6C8CA3,
  ];

  void _spawnCar() {
    for (int attempt = 0; attempt < 30; attempt++) {
      final int i = rnd.nextInt(World.rows + 1);
      final int j = rnd.nextInt(World.cols + 1);
      if (!_nodeOk(i, j)) continue;
      final Vec3 p = _nodePos(i, j);
      if (p.distanceTo(player.pos) < 22) continue;
      final Car car = Car(
        pos: p,
        color: _carColors[rnd.nextInt(_carColors.length)],
        maxSpeed: 5.5 + rnd.nextDouble() * 3.5,
      );
      car.nodeI = i;
      car.nodeJ = j;
      _pickNextNode(car);
      cars.add(car);
      return;
    }
  }

  // ------- التقاطعات (مسار العربيات) -------
  Vec3 _nodePos(int i, int j) =>
      Vec3(World.streetCenter(j), 0, World.streetCenter(i));

  bool _nodeOk(int i, int j) {
    if (i < 0 || j < 0 || i > World.rows || j > World.cols) return false;
    if (i == World.riverRow) return j.isOdd; // التقاطع ده على كوبري
    return true;
  }

  bool _edgeOk(int i1, int j1, int i2, int j2) {
    if (!_nodeOk(i1, j1) || !_nodeOk(i2, j2)) return false;
    final Vec3 a = _nodePos(i1, j1);
    final Vec3 b = _nodePos(i2, j2);
    final Vec3 mid = (a + b) * 0.5;
    return !world.isWater(mid.x, mid.z);
  }

  void _pickNextNode(Car car) {
    final List<List<int>> options = <List<int>>[];
    final List<List<int>> straight = <List<int>>[];
    final List<List<int>> dirs = <List<int>>[
      <int>[1, 0],
      <int>[-1, 0],
      <int>[0, 1],
      <int>[0, -1],
    ];
    for (final List<int> d in dirs) {
      final int ni = car.nodeI + d[0];
      final int nj = car.nodeJ + d[1];
      if (!_edgeOk(car.nodeI, car.nodeJ, ni, nj)) continue;
      options.add(<int>[ni, nj]);
      // نفس اتجاه الحركة الحالي = تكمّل على طول
      final Vec3 cur = car.target - car.pos;
      if (cur.length > 0.1) {
        final Vec3 nd = _nodePos(ni, nj) - _nodePos(car.nodeI, car.nodeJ);
        if (cur.normalized().dot(nd.normalized()) > 0.7) {
          straight.add(<int>[ni, nj]);
        }
      }
    }
    if (options.isEmpty) {
      car.alive = false;
      return;
    }
    List<int> pick;
    if (straight.isNotEmpty && rnd.nextDouble() < 0.62) {
      pick = straight[rnd.nextInt(straight.length)];
    } else {
      pick = options[rnd.nextInt(options.length)];
    }
    car.nodeI = pick[0];
    car.nodeJ = pick[1];
    final Vec3 nodeP = _nodePos(car.nodeI, car.nodeJ);
    final Vec3 travel = (nodeP - car.pos);
    final Vec3 dir = travel.length < 0.01
        ? const Vec3(0, 0, 1)
        : Vec3(travel.x, 0, travel.z).normalized();
    final Vec3 side = Vec3(dir.z, 0, -dir.x);
    car.target = nodeP + side * 1.7; // يمشي على يمين الشارع
    car.facing = angleOf(dir.x, dir.z);
  }

  // ------- الموجات -------
  void _beginWave() {
    pendingSpawns = math.min(4 + wave * 2, 16);
    spawnTimer = 0.4;
    waveGap = 0;
    player.bombs = math.min(player.bombs + 1, 6);
    player.ammo = Player.magSize;
  }

  void _spawnEnemy() {
    final Vec3 p = world.randomWalkable(rnd, player.pos, 24, 52);
    final int kind = (wave >= 3 && rnd.nextDouble() < 0.3) ? 1 : 0;
    final Enemy e = Enemy(pos: p, kind: kind)..init();
    enemies.add(e);
  }

  // ------- المدخلات -------
  void setMoveInput(Offset value) {
    moveInput = value;
    if (value.distance > 0.1) {
      tapWalking = false;
      tapTarget = null;
    }
  }

  void setFiring(bool value) {
    firing = value;
  }

  void tapWorld(Vec3 point) {
    tapTarget = point;
    tapWalking = true;
    final Vec3 d = point - player.pos;
    if (d.length > 0.3) {
      player.facing = angleOf(d.x, d.z);
    }
  }

  void releaseTap() {
    tapWalking = false;
  }

  void reload() {
    if (player.reloading || player.ammo >= Player.magSize) return;
    player.reloadTimer = 1.1;
  }

  void throwBomb() {
    if (player.bombs <= 0 || isOver) return;
    player.bombs--;
    final Vec3 dir = dirFromAngle(player.facing);
    bombs.add(Bomb(
      pos: player.pos + dir * 0.7 + const Vec3(0, 1.3, 0),
      vel: dir * 11 + const Vec3(0, 4.5, 0),
    ));
  }

  // ================= التحديث الرئيسي =================
  void update(double rawDt) {
    final double dt = rawDt > 0.05 ? 0.05 : rawDt;
    time += dt;
    _adaptQuality(rawDt);

    if (phase == GamePhase.gameOver) {
      _updateEffects(dt);
      _updatePeds(dt);
      camShake = math.max(0, camShake - dt * 2.2);
      notifyListeners();
      return;
    }

    // الكاميرا بتلف ورا اللاعب بالراحة
    camYaw += clampD(angleDelta(camYaw, player.facing), -7 * dt, 7 * dt);

    _updatePlayer(dt);
    _updateBullets(dt);
    _updateEnemies(dt);
    _updateBombs(dt);
    _updateEffects(dt);
    _updatePeds(dt);
    _updateCars(dt);
    _updateWaves(dt);

    camShake = math.max(0, camShake - dt * 2.2);
    damageFlash = math.max(0, damageFlash - dt * 1.6);
    hitMarker = math.max(0, hitMarker - dt * 2.5);
    notifyListeners();
  }

  void _updatePlayer(double dt) {
    final Player p = player;
    p.fireTimer -= dt;
    p.hitFlash = math.max(0, p.hitFlash - dt * 3);
    p.invuln = math.max(0, p.invuln - dt);
    if (p.reloadTimer > 0) {
      p.reloadTimer -= dt;
      if (p.reloadTimer <= 0) {
        p.reloadTimer = 0;
        p.ammo = Player.magSize;
      }
    }

    Vec3 wish = Vec3.zero;
    if (moveInput.distance > 0.12) {
      // الجويستيك بيتحرك في مساحة الكاميرا، بنحوّله لاتجاه في العالم
      final Vec3 f = dirFromAngle(camYaw);
      final Vec3 r = Vec3(f.z, 0, -f.x);
      wish = r * moveInput.dx + f * (-moveInput.dy);
      final double len = wish.length;
      if (len > 1) wish = wish * (1 / len);
    } else if (tapWalking && tapTarget != null) {
      final Vec3 d = tapTarget! - p.pos;
      final double len = math.sqrt(d.x * d.x + d.z * d.z);
      if (len > 0.8) wish = Vec3(d.x / len, 0, d.z / len);
    }

    if (wish.length > 0.02) {
      final double speed = p.reloading ? 5.0 : 7.0;
      final double want = angleOf(wish.x, wish.z);
      p.facing += clampD(angleDelta(p.facing, want), -11 * dt, 11 * dt);
      p.pos = world.moveCircle(p.pos, wish * (speed * dt), Player.radius);
      p.walkPhase += dt * 9;
    } else {
      p.walkPhase += dt * 1.2;
    }

    if (firing && p.fireTimer <= 0 && !p.reloading) _shoot();
  }

  void _shoot() {
    final Player p = player;
    if (p.ammo <= 0) {
      reload();
      return;
    }
    p.ammo--;
    p.fireTimer = 0.135;

    Vec3 aim = dirFromAngle(p.facing);
    // أوتو إيم: أقرب عدو في مقدمة اللاعب
    Enemy? best;
    double bestDist = 34;
    for (final Enemy e in enemies) {
      if (!e.alive) continue;
      final Vec3 d = e.pos - p.pos;
      final double dist = math.sqrt(d.x * d.x + d.z * d.z);
      if (dist > bestDist) continue;
      if (angleDelta(p.facing, angleOf(d.x, d.z)).abs() > 1.15) continue;
      best = e;
      bestDist = dist;
    }
    if (best != null) {
      final Vec3 d = best.pos - p.pos;
      aim = Vec3(d.x, 0, d.z).normalized();
      p.facing = angleOf(aim.x, aim.z);
    }

    final Vec3 start = p.pos + aim * 0.9 + const Vec3(0, 1.25, 0);
    bullets.add(Bullet(pos: start, vel: aim * 62, fromPlayer: true, damage: 26));
    for (int i = 0; i < 3; i++) {
      particles.add(Particle(
        start,
        aim * (2 + rnd.nextDouble() * 3) +
            Vec3((rnd.nextDouble() - 0.5) * 2, rnd.nextDouble() * 1.5,
                (rnd.nextDouble() - 0.5) * 2),
        Pal.bulletPlayer,
        0.12 + rnd.nextDouble() * 0.1,
        0.07,
      ));
    }
    camShake = math.max(camShake, 0.05);
  }

  void _updateBullets(double dt) {
    for (int i = bullets.length - 1; i >= 0; i--) {
      final Bullet b = bullets[i];
      b.pos = b.pos + b.vel * dt;
      b.life -= dt;
      if (b.life <= 0) {
        bullets.removeAt(i);
        continue;
      }
      if (b.pos.y < 0.08 || world.blocked(b.pos.x, b.pos.z, 0.06)) {
        _spark(b.pos, b.fromPlayer ? Pal.bulletPlayer : Pal.bulletEnemy);
        bullets.removeAt(i);
        continue;
      }
      if (b.fromPlayer) {
        bool hit = false;
        for (final Enemy e in enemies) {
          if (!e.alive) continue;
          final double dx = e.pos.x - b.pos.x;
          final double dz = e.pos.z - b.pos.z;
          final double rr = e.radius + 0.4;
          if (dx * dx + dz * dz < rr * rr && b.pos.y < 2.1) {
            e.health -= b.damage;
            e.hitFlash = 1;
            _spark(b.pos, Pal.blood);
            hit = true;
            if (e.health <= 0) _killEnemy(e);
            break;
          }
        }
        if (hit) {
          bullets.removeAt(i);
          continue;
        }
      } else {
        final double dx = player.pos.x - b.pos.x;
        final double dz = player.pos.z - b.pos.z;
        if (dx * dx + dz * dz < 0.4 && b.pos.y < 1.9) {
          _damagePlayer(b.damage);
          bullets.removeAt(i);
          continue;
        }
      }
    }
  }

  void _updateEnemies(double dt) {
    for (int i = enemies.length - 1; i >= 0; i--) {
      final Enemy e = enemies[i];
      if (!e.alive) {
        enemies.removeAt(i);
        continue;
      }
      e.hitFlash = math.max(0, e.hitFlash - dt * 3);

      final Vec3 toP = player.pos - e.pos;
      final double dist = math.sqrt(toP.x * toP.x + toP.z * toP.z);
      final Vec3 dir = dist > 0.01
          ? Vec3(toP.x / dist, 0, toP.z / dist)
          : const Vec3(0, 0, 1);
      e.facing = angleOf(dir.x, dir.z);

      final double speed = e.kind == 1 ? 2.5 : 3.4;
      Vec3 move;
      if (dist > 8.5) {
        move = dir * speed;
      } else {
        e.strafeTimer -= dt;
        if (e.strafeTimer <= 0) {
          e.strafeTimer = 1.1 + rnd.nextDouble() * 1.6;
          e.strafeDir = rnd.nextDouble() < 0.5 ? -1 : 1;
        }
        final Vec3 side = Vec3(dir.z, 0, -dir.x) * e.strafeDir;
        move = side * (speed * 0.85) + dir * (speed * 0.15);
      }
      e.pos = world.moveCircle(e.pos, move * dt, e.radius);
      e.walkPhase += dt * 7;

      e.fireTimer -= dt;
      if (e.fireTimer <= 0 && dist < 26 && dist > 1.2) {
        e.fireTimer = (e.kind == 1 ? 0.85 : 1.4) + rnd.nextDouble() * 0.9;
        final double spread = (rnd.nextDouble() - 0.5) * 0.15;
        final Vec3 aim = dirFromAngle(angleOf(dir.x, dir.z) + spread);
        final Vec3 start = e.pos + aim * 0.6 + const Vec3(0, 1.15, 0);
        bullets.add(Bullet(
          pos: start,
          vel: aim * (e.kind == 1 ? 30 : 24),
          fromPlayer: false,
          damage: e.kind == 1 ? 11 : 7,
        ));
        _spark(start, Pal.bulletEnemy);
      }
    }
  }

  void _damagePlayer(double dmg) {
    if (player.invuln > 0 || isOver) return;
    player.health -= dmg;
    player.hitFlash = 1;
    player.invuln = 0.18;
    damageFlash = math.min(1, damageFlash + 0.6);
    camShake = math.max(camShake, 0.2);
    if (player.health <= 0) {
      player.health = 0;
      phase = GamePhase.gameOver;
      camShake = 0.55;
    }
  }

  void _killEnemy(Enemy e) {
    if (!e.alive) return;
    e.alive = false;
    kills++;
    score += e.kind == 1 ? 25 : 10;
    hitMarker = 1;
    camShake = math.max(camShake, 0.13);
    decals.add(Decal(
      Vec3(e.pos.x, 0.07, e.pos.z),
      0.9 + rnd.nextDouble() * 0.7,
      0x8C3A1210,
    ));
    for (int i = 0; i < 14; i++) {
      particles.add(Particle(
        Vec3(e.pos.x, 0.6 + rnd.nextDouble() * 0.9, e.pos.z),
        Vec3((rnd.nextDouble() - 0.5) * 5, 1 + rnd.nextDouble() * 4,
            (rnd.nextDouble() - 0.5) * 5),
        i.isEven ? Pal.blood : 0xFF8E2B2B,
        0.5 + rnd.nextDouble() * 0.5,
        0.1 + rnd.nextDouble() * 0.08,
      ));
    }
    while (decals.length > 46) {
      decals.removeAt(0);
    }
  }

  void _updateBombs(double dt) {
    for (int i = bombs.length - 1; i >= 0; i--) {
      final Bomb b = bombs[i];
      b.vel = Vec3(b.vel.x, b.vel.y - 20 * dt, b.vel.z);
      b.pos = b.pos + b.vel * dt;
      if (b.pos.y < 0.2) {
        b.pos = b.pos.withY(0.2);
        b.vel = Vec3(b.vel.x * 0.45, -b.vel.y * 0.28, b.vel.z * 0.45);
      }
      b.fuse -= dt;
      if (b.fuse <= 0) {
        bombs.removeAt(i);
        _explode(b.pos);
      }
    }
  }

  void _explode(Vec3 at) {
    const double radius = 8.5;
    booms.add(Boom(Vec3(at.x, 0.35, at.z), radius, 0.8));
    camShake = math.max(camShake, 0.5);
    decals.add(Decal(Vec3(at.x, 0.08, at.z), radius * 0.75, 0x66201A16));
    for (final Enemy e in enemies) {
      if (!e.alive) continue;
      final double d = e.pos.distanceTo(at);
      if (d < radius) {
        e.health -= 40 + 120 * (1 - d / radius);
        e.hitFlash = 1;
        if (e.health <= 0) _killEnemy(e);
      }
    }
    for (int i = 0; i < 30; i++) {
      final double a = rnd.nextDouble() * math.pi * 2;
      final double sp = 3 + rnd.nextDouble() * 9;
      particles.add(Particle(
        Vec3(at.x, 0.5 + rnd.nextDouble() * 0.8, at.z),
        Vec3(math.cos(a) * sp, 2 + rnd.nextDouble() * 7, math.sin(a) * sp),
        i.isEven ? Pal.explosion : Pal.explosionCore,
        0.4 + rnd.nextDouble() * 0.5,
        0.16 + rnd.nextDouble() * 0.16,
      ));
    }
    while (decals.length > 46) {
      decals.removeAt(0);
    }
  }

  void _updateEffects(double dt) {
    for (int i = booms.length - 1; i >= 0; i--) {
      booms[i].life += dt;
      if (booms[i].life >= booms[i].maxLife) booms.removeAt(i);
    }
    for (int i = particles.length - 1; i >= 0; i--) {
      final Particle p = particles[i];
      p.vel = Vec3(p.vel.x, p.vel.y - 18 * dt, p.vel.z);
      p.pos = p.pos + p.vel * dt;
      if (p.pos.y < 0.05) {
        p.pos = p.pos.withY(0.05);
        p.vel = Vec3(p.vel.x * 0.5, 0, p.vel.z * 0.5);
      }
      p.life -= dt;
      if (p.life <= 0) particles.removeAt(i);
    }
    while (particles.length > 220) {
      particles.removeAt(0);
    }
  }

  void _updatePeds(double dt) {
    for (final Ped p in peds) {
      p.t += p.speed * p.dir * dt;
      p.pos = p.positionAt(p.t);
    }
  }

  void _updateCars(double dt) {
    for (int i = cars.length - 1; i >= 0; i--) {
      final Car c = cars[i];
      if (!c.alive) {
        cars.removeAt(i);
        continue;
      }
      final Vec3 toTarget = c.target - c.pos;
      final double dist =
          math.sqrt(toTarget.x * toTarget.x + toTarget.z * toTarget.z);
      if (dist < 1.1) {
        _pickNextNode(c);
        if (!c.alive) {
          cars.removeAt(i);
          continue;
        }
      }
      final Vec3 dir = dist > 0.01
          ? Vec3(toTarget.x / dist, 0, toTarget.z / dist)
          : dirFromAngle(c.facing);

      // لو في حد قدام العربية بتقف
      final Vec3 ahead = c.pos + dir * 3.6;
      bool blockedAhead = false;
      if ((player.pos.x - ahead.x).abs() < 1.8 &&
          (player.pos.z - ahead.z).abs() < 1.8) {
        blockedAhead = true;
      }
      if (!blockedAhead) {
        for (final Ped p in peds) {
          if ((p.pos.x - ahead.x).abs() < 1.4 &&
              (p.pos.z - ahead.z).abs() < 1.4) {
            blockedAhead = true;
            break;
          }
        }
      }
      final double want = blockedAhead ? 0 : c.maxSpeed;
      c.speed += clampD(want - c.speed, -10 * dt, 6 * dt);
      c.pos = c.pos + dir * (c.speed * dt);
      c.facing +=
          clampD(angleDelta(c.facing, angleOf(dir.x, dir.z)), -5 * dt, 5 * dt);
      c.wheelPhase += c.speed * dt * 1.6;

      if (!world.insideBounds(c.pos.x, c.pos.z)) {
        c.pos = c.target;
      }
    }
  }

  void _updateWaves(double dt) {
    if (pendingSpawns > 0) {
      spawnTimer -= dt;
      if (spawnTimer <= 0 && enemies.length < 9) {
        _spawnEnemy();
        pendingSpawns--;
        spawnTimer = 0.85;
      }
    } else if (enemies.isEmpty) {
      waveGap += dt;
      if (waveGap > 2.0) {
        wave++;
        _beginWave();
      }
    }
  }

  void _spark(Vec3 at, int color) {
    for (int i = 0; i < 3; i++) {
      particles.add(Particle(
        at,
        Vec3((rnd.nextDouble() - 0.5) * 4, rnd.nextDouble() * 3,
            (rnd.nextDouble() - 0.5) * 4),
        color,
        0.16 + rnd.nextDouble() * 0.14,
        0.07,
      ));
    }
  }

  /// بيقيس أداء الجهاز ويقلّل التفاصيل لو اللعبة بطيئة.
  void _adaptQuality(double frameDt) {
    _perfAccum += frameDt;
    _perfFrames++;
    if (_perfAccum < 1.0) return;
    final double avg = _perfAccum / _perfFrames;
    _perfAccum = 0;
    _perfFrames = 0;
    if (avg > 0.026 && quality < 2) {
      quality++;
      _goodStreak = 0;
    } else if (avg < 0.014) {
      _goodStreak++;
      if (_goodStreak > 3 && quality > 0) {
        quality--;
        _goodStreak = 0;
      }
    } else {
      _goodStreak = 0;
    }
  }
}

// =============================================================================
//  8) الرسم: بنبني المشهد (polygons) كل فريم وبعدين نرسمه.
//     الترتيب: سما، أرض ومية وأرصفة، وبعدين كل المجسمات مرتّبة بالأبعد للأقرب.
// =============================================================================

class Renderer {
  Renderer(this.game);

  final Game game;
  final Scene scene = Scene();
  final Camera cam = Camera();
  final math.Random shakeRnd = math.Random(7);
  final Paint _paint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.fill;

  double get _worldSize => World.size;

  void paint(Canvas canvas, Size size) {
    _drawSky(canvas, size);
    _setupCamera(size);
    _drawGround();
    _drawCity();
    _drawEntities();
    scene.draw(canvas);
    _drawCrosshair(canvas, size);
  }

  void _drawSky(Canvas canvas, Size size) {
    final Rect rect = Rect.fromLTWH(0, 0, size.width, size.height);
    _paint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFF0A1526),
        Color(0xFF2C4257),
        Color(0xFF6E8496),
        Color(0xFF9AA9B4),
      ],
      stops: <double>[0.0, 0.42, 0.72, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, _paint);
    _paint.shader = null;
  }

  void _setupCamera(Size size) {
    final Player p = game.player;
    final Vec3 fwd = dirFromAngle(game.camYaw);
    Vec3 eye = p.pos - fwd * 8.4 + const Vec3(0, 4.35, 0);
    final double s = game.camShake;
    if (s > 0.002) {
      eye = eye +
          Vec3((shakeRnd.nextDouble() - 0.5) * s * 2.2,
              (shakeRnd.nextDouble() - 0.5) * s * 1.6,
              (shakeRnd.nextDouble() - 0.5) * s * 2.2);
    }
    final Vec3 target = p.pos + fwd * 3.2 + const Vec3(0, 1.55, 0);
    cam.lookAt(eye: eye, target: target, size: size, fovYDeg: 62);
    scene.begin(cam);
  }

  /// وش أفقي على الأرض (y ثابت).
  void _flatQuad(double x0, double z0, double x1, double z1, double y, int color) {
    scene.face(
      <Vec3>[
        Vec3(x0, y, z0),
        Vec3(x1, y, z0),
        Vec3(x1, y, z1),
        Vec3(x0, y, z1),
      ],
      color,
      normal: Vec3.upAxis,
      cull: false,
    );
  }

  void _drawGround() {
    final double w = _worldSize;
    // أسفلت الشوارع
    _flatQuad(0, 0, w, w, 0, Pal.asphalt);

    // مية النهر (بموجات متحركة)
    const int segX = 14;
    const int segZ = 4;
    final double rz0 = World.riverZ0;
    final double rz1 = World.riverZ1;
    final double stepX = w / segX;
    final double stepZ = (rz1 - rz0) / segZ;
    for (int j = 0; j < segZ; j++) {
      for (int i = 0; i < segX; i++) {
        final double wave =
            math.sin(game.time * 1.7 + i * 0.85 + j * 1.4) * 0.5 + 0.5;
        final int color = mixColor(Pal.waterDeep, Pal.waterHi, wave * 0.55);
        _flatQuad(i * stepX, rz0 + j * stepZ, (i + 1) * stepX,
            rz0 + (j + 1) * stepZ, World.waterLevel, color);
      }
    }

    // أرصفة البلوكات (مرفوعة شوية)
    for (int iz = 0; iz < World.rows; iz++) {
      if (iz == World.riverRow) continue;
      for (int ix = 0; ix < World.cols; ix++) {
        final double x0 = World.blockStart(ix);
        final double z0 = World.blockStart(iz);
        if ((x0 - game.player.pos.x).abs() > 78) continue;
        if ((z0 - game.player.pos.z).abs() > 78) continue;
        _flatQuad(x0, z0, x0 + World.blockSize, z0 + World.blockSize,
            World.sidewalkHeight, Pal.sidewalkTop);
        _flatQuad(x0 + 0.8, z0 + 0.8, x0 + World.blockSize - 0.8,
            z0 + World.blockSize - 0.8, World.sidewalkHeight + 0.01, Pal.plot);
      }
    }

    // خطوط الشوارع
    if (game.quality < 2) _drawRoadLines();

    // آثار الدم والانفجارات
    for (final Decal d in game.decals) {
      _flatQuad(d.pos.x - d.radius, d.pos.z - d.radius, d.pos.x + d.radius,
          d.pos.z + d.radius, d.pos.y, d.color);
    }
  }

  void _drawRoadLines() {
    final Player p = game.player;
    const double dash = 2.2;
    const double gap = 5.0;
    final double w = _worldSize;
    for (int j = 0; j <= World.cols; j++) {
      final double x = World.streetCenter(j);
      if ((x - p.pos.x).abs() > 42) continue;
      for (double z = 2; z < w - 2; z += dash + gap) {
        if ((z - p.pos.z).abs() > 46) continue;
        if (world_isWater(x, z + dash * 0.5)) continue;
        _flatQuad(x - 0.16, z, x + 0.16, z + dash, 0.04, Pal.line);
      }
    }
    for (int i = 0; i <= World.rows; i++) {
      if (i == World.riverRow) continue;
      final double z = World.streetCenter(i);
      if ((z - p.pos.z).abs() > 42) continue;
      for (double x = 2; x < w - 2; x += dash + gap) {
        if ((x - p.pos.x).abs() > 46) continue;
        _flatQuad(x, z - 0.16, x + dash, z + 0.16, 0.04, Pal.line);
      }
    }
  }

  bool world_isWater(double x, double z) => game.world.isWater(x, z);

  /// لون بعيد بيقرب من لون الضباب.
  int _fog(int color, double t) =>
      t <= 0.001 ? color : mixColor(color, Pal.fog, t);

  /// معامل الضباب حسب البُعد عن الكاميرا.
  double _fogAt(double dist) {
    final double t = (dist - 34) / 74;
    return (t < 0 ? 0 : (t > 1 ? 1 : t)) * 0.92;
  }

  /// بيرسم صندوق 3D بمركز [c] وأبعاد [sx] عرض، [sy] ارتفاع، [sz] طول،
  /// ولف حول المحور الرأسي بزاوية [yaw]. الأوشوش اللي مش ناحية الكاميرا بتتشال.
  void _box(
    Vec3 c,
    double sx,
    double sy,
    double sz,
    double yaw, {
    required int top,
    required int px,
    required int nx,
    required int pz,
    required int nz,
    double fogT = 0,
    bool drawTop = true,
  }) {
    final double cs = math.cos(yaw);
    final double sn = math.sin(yaw);
    final double hx = sx * 0.5;
    final double hz = sz * 0.5;
    final double yb = c.y - sy * 0.5;
    final double yt = c.y + sy * 0.5;

    Vec3 corner(double lx, double lz, double y) =>
        Vec3(c.x + lx * cs + lz * sn, y, c.z - lx * sn + lz * cs);

    final Vec3 a = corner(-hx, -hz, yb);
    final Vec3 b = corner(hx, -hz, yb);
    final Vec3 d = corner(hx, hz, yb);
    final Vec3 e = corner(-hx, hz, yb);

    final Vec3 nPx = Vec3(cs, 0, -sn);
    final Vec3 nNx = Vec3(-cs, 0, sn);
    final Vec3 nPz = Vec3(sn, 0, cs);
    final Vec3 nNz = Vec3(-sn, 0, -cs);

    scene.face(<Vec3>[
      Vec3(b.x, yb, b.z),
      Vec3(d.x, yb, d.z),
      Vec3(d.x, yt, d.z),
      Vec3(b.x, yt, b.z),
    ], _fog(px, fogT), normal: nPx);

    scene.face(<Vec3>[
      Vec3(e.x, yb, e.z),
      Vec3(a.x, yb, a.z),
      Vec3(a.x, yt, a.z),
      Vec3(e.x, yt, e.z),
    ], _fog(nx, fogT), normal: nNx);

    scene.face(<Vec3>[
      Vec3(d.x, yb, d.z),
      Vec3(e.x, yb, e.z),
      Vec3(e.x, yt, e.z),
      Vec3(d.x, yt, d.z),
    ], _fog(pz, fogT), normal: nPz);

    scene.face(<Vec3>[
      Vec3(a.x, yb, a.z),
      Vec3(b.x, yb, b.z),
      Vec3(b.x, yt, b.z),
      Vec3(a.x, yt, a.z),
    ], _fog(nz, fogT), normal: nNz);

    if (drawTop) {
      scene.face(<Vec3>[
        Vec3(a.x, yt, a.z),
        Vec3(b.x, yt, b.z),
        Vec3(d.x, yt, d.z),
        Vec3(e.x, yt, e.z),
      ], _fog(top, fogT), normal: Vec3.upAxis);
    }
  }

  void _drawCity() {
    _drawBuildings();
    _drawBridges();
    _drawQuays();
    _drawProps();
  }

  void _drawBuildings() {
    final Vec3 camPos = cam.pos;
    final double maxDist = game.quality == 0 ? 108 : (game.quality == 1 ? 90 : 72);
    for (final Building b in game.world.buildings) {
      final Vec3 c = b.center;
      final double dx = c.x - camPos.x;
      final double dz = c.z - camPos.z;
      final double dist2 = dx * dx + dz * dz;
      final double limit = maxDist + b.rect.width;
      if (dist2 > limit * limit) continue;
      if (dx * cam.forward.x + dz * cam.forward.z < -14 && dist2 > 500) continue;

      final double dist = math.sqrt(dist2);
      final double fogT = _fogAt(dist);
      _box(
        c,
        b.rect.width,
        b.height,
        b.rect.height,
        0,
        top: b.topColor,
        px: b.faceXColor,
        nx: b.faceNegXColor,
        pz: b.faceZColor,
        nz: b.faceNegZColor,
        fogT: fogT,
      );

      if (game.quality == 0 && dist < 42) {
        _drawWindows(b, fogT);
      }
      if (b.hasRoofProp && dist < 62) {
        final double y = b.height + 0.55;
        _box(
          Vec3(b.rect.center.dx, y, b.rect.center.dy),
          math.min(2.6, b.rect.width * 0.4),
          1.1,
          math.min(2.6, b.rect.height * 0.4),
          0,
          top: shade(b.roofPropColor, 1.1),
          px: b.roofPropColor,
          nx: shade(b.roofPropColor, 0.85),
          pz: shade(b.roofPropColor, 0.75),
          nz: b.roofPropColor,
          fogT: fogT,
        );
      }
    }
  }

  /// شبابيك على أوشوش المبنى.
  void _drawWindows(Building b, double fogT) {
    final int winColor = _fog(b.windowColor, fogT);
    final double y0 = 2.4;
    final double y1 = b.height - 1.6;
    if (y1 <= y0 + 1.2) return;
    final int rows = ((y1 - y0) / 3.2).floor().clamp(1, 4);
    const int cols = 3;
    final double gapY = (y1 - y0) / rows;
    final Rect r = b.rect;

    void side(double x0, double z0, double x1, double z1, Vec3 n) {
      for (int i = 0; i < cols; i++) {
        for (int k = 0; k < rows; k++) {
          final double t0 = (i + 0.3) / cols;
          final double t1 = (i + 0.75) / cols;
          final double ya = y0 + k * gapY + 0.5;
          final double yb = ya + gapY * 0.5;
          final double ax = x0 + (x1 - x0) * t0 + n.x * 0.07;
          final double az = z0 + (z1 - z0) * t0 + n.z * 0.07;
          final double bx = x0 + (x1 - x0) * t1 + n.x * 0.07;
          final double bz = z0 + (z1 - z0) * t1 + n.z * 0.07;
          scene.face(<Vec3>[
            Vec3(ax, ya, az),
            Vec3(bx, ya, bz),
            Vec3(bx, yb, bz),
            Vec3(ax, yb, az),
          ], winColor, normal: n);
        }
      }
    }

    side(r.left, r.top, r.right, r.top, const Vec3(0, 0, -1));
    side(r.left, r.bottom, r.right, r.bottom, const Vec3(0, 0, 1));
    side(r.left, r.top, r.left, r.bottom, const Vec3(-1, 0, 0));
    side(r.right, r.top, r.right, r.bottom, const Vec3(1, 0, 0));
  }

  void _drawBridges() {
    final Vec3 camPos = cam.pos;
    for (final Rect b in game.world.bridges) {
      final double cx = b.center.dx;
      final double cz = b.center.dy;
      final double dist = math.sqrt(
          (cx - camPos.x) * (cx - camPos.x) + (cz - camPos.z) * (cz - camPos.z));
      if (dist > 120) continue;
      final double fogT = _fogAt(dist);
      final double len = b.height;
      final double zc = b.top + len * 0.5;
      _flatQuad(b.left, b.top, b.right, b.bottom, 0.06, _fog(Pal.bridgeDeck, fogT));
      for (final double x in <double>[b.left + 0.22, b.right - 0.22]) {
        _box(
          Vec3(x, 0.62, zc),
          0.42,
          1.15,
          len,
          0,
          top: _fog(shade(Pal.bridgeRail, 1.15), fogT),
          px: _fog(Pal.bridgeRail, fogT),
          nx: _fog(shade(Pal.bridgeRail, 0.8), fogT),
          pz: _fog(shade(Pal.bridgeRail, 0.9), fogT),
          nz: _fog(shade(Pal.bridgeRail, 0.9), fogT),
        );
      }
      for (int i = 0; i < 2; i++) {
        final double z = b.top + len * (i == 0 ? 0.32 : 0.68);
        _box(
          Vec3(cx, -0.55, z),
          b.width * 0.72,
          1.5,
          1.6,
          0,
          top: _fog(Pal.stone, fogT),
          px: _fog(shade(Pal.stone, 0.8), fogT),
          nx: _fog(Pal.stone, fogT),
          pz: _fog(shade(Pal.stone, 0.7), fogT),
          nz: _fog(shade(Pal.stone, 0.9), fogT),
        );
      }
    }
  }

  /// حيطة الشط على ضفتي النهر.
  void _drawQuays() {
    final double rz0 = World.riverZ0;
    final double rz1 = World.riverZ1;
    final double w = _worldSize;
    final double camX = cam.pos.x;
    const double seg = 18;
    for (double x = 0; x < w; x += seg) {
      final double x1 = math.min(x + seg, w);
      if (x1 < camX - 95 || x > camX + 95) continue;
      final double mid = (x + x1) * 0.5;
      if (game.world.isBridgeAt(mid, rz0)) continue;
      final double yb = World.waterLevel;
      scene.face(<Vec3>[
        Vec3(x, yb, rz0),
        Vec3(x1, yb, rz0),
        Vec3(x1, 0.25, rz0),
        Vec3(x, 0.25, rz0),
      ], Pal.stone, normal: const Vec3(0, 0, -1));
      scene.face(<Vec3>[
        Vec3(x1, yb, rz1),
        Vec3(x, yb, rz1),
        Vec3(x, 0.25, rz1),
        Vec3(x1, 0.25, rz1),
      ], shade(Pal.stone, 0.82), normal: const Vec3(0, 0, 1));
    }
  }

  /// أعمدة النور والشجر والصناديق على الأرصفة.
  void _drawProps() {
    if (game.quality >= 2) return;
    final double maxDist = game.quality == 0 ? 68 : 44;
    final Vec3 camPos = cam.pos;
    for (final Prop prop in game.world.props) {
      final double dx = prop.pos.x - camPos.x;
      final double dz = prop.pos.z - camPos.z;
      final double dist2 = dx * dx + dz * dz;
      if (dist2 > maxDist * maxDist) continue;
      if (dx * cam.forward.x + dz * cam.forward.z < -6 && dist2 > 120) continue;
      final double fogT = _fogAt(math.sqrt(dist2));
      final double y = World.sidewalkHeight;

      if (prop.kind == 0) {
        _box(
          Vec3(prop.pos.x, y + 2.1, prop.pos.z),
          0.2,
          4.2,
          0.2,
          0,
          top: _fog(Pal.lampPole, fogT),
          px: _fog(shade(Pal.lampPole, 0.8), fogT),
          nx: _fog(Pal.lampPole, fogT),
          pz: _fog(shade(Pal.lampPole, 0.7), fogT),
          nz: _fog(shade(Pal.lampPole, 0.9), fogT),
        );
        _box(
          Vec3(prop.pos.x, y + 4.3, prop.pos.z),
          0.95,
          0.26,
          0.6,
          0,
          top: _fog(Pal.lampGlow, fogT),
          px: _fog(Pal.lampGlow, fogT),
          nx: _fog(shade(Pal.lampGlow, 0.7), fogT),
          pz: _fog(Pal.lampGlow, fogT),
          nz: _fog(shade(Pal.lampGlow, 0.8), fogT),
        );
      } else if (prop.kind == 1) {
        final double s = prop.scale;
        _box(
          Vec3(prop.pos.x, y + 0.9, prop.pos.z),
          0.42,
          1.8,
          0.42,
          0,
          top: _fog(Pal.treeTrunk, fogT),
          px: _fog(shade(Pal.treeTrunk, 0.85), fogT),
          nx: _fog(Pal.treeTrunk, fogT),
          pz: _fog(shade(Pal.treeTrunk, 0.75), fogT),
          nz: _fog(shade(Pal.treeTrunk, 0.95), fogT),
        );
        _box(
          Vec3(prop.pos.x, y + 2.9 * s, prop.pos.z),
          2.7 * s,
          2.5 * s,
          2.7 * s,
          0,
          top: _fog(Pal.treeLeafHi, fogT),
          px: _fog(Pal.treeLeaf, fogT),
          nx: _fog(shade(Pal.treeLeaf, 0.82), fogT),
          pz: _fog(shade(Pal.treeLeaf, 0.72), fogT),
          nz: _fog(shade(Pal.treeLeaf, 0.9), fogT),
        );
      } else {
        _box(
          Vec3(prop.pos.x, y + 0.55, prop.pos.z),
          1.5,
          1.1,
          1.5,
          0.4,
          top: _fog(shade(prop.color, 1.15), fogT),
          px: _fog(prop.color, fogT),
          nx: _fog(shade(prop.color, 0.8), fogT),
          pz: _fog(shade(prop.color, 0.7), fogT),
          nz: _fog(shade(prop.color, 0.9), fogT),
        );
      }
    }
  }

  void _drawEntities() {
    _drawPeds();
    _drawCars();
    _drawEnemies();
    _drawPlayer();
    _drawBombs();
    _drawBooms();
    _drawBullets();
    _drawParticles();
  }

  void _drawBullets() {
    for (final Bullet b in game.bullets) {
      final double yaw = angleOf(b.vel.x, b.vel.z);
      final int color = b.fromPlayer ? Pal.bulletPlayer : Pal.bulletEnemy;
      _box(
        b.pos,
        0.13,
        0.13,
        1.5,
        yaw,
        top: color,
        px: color,
        nx: color,
        pz: color,
        nz: color,
      );
    }
  }

  void _drawBombs() {
    for (final Bomb b in game.bombs) {
      final bool blink = (b.fuse * 6).floor().isEven;
      final int color = blink ? 0xFF303338 : 0xFFB33A2B;
      _box(
        b.pos,
        0.42,
        0.42,
        0.42,
        game.time * 3,
        top: shade(color, 1.2),
        px: color,
        nx: shade(color, 0.8),
        pz: shade(color, 0.7),
        nz: shade(color, 0.9),
      );
    }
  }

  void _drawBooms() {
    for (final Boom boom in game.booms) {
      final double t = boom.t;
      final double r = boom.radius * (0.25 + t * 0.9);
      final int alpha = ((1 - t) * 235).toInt().clamp(0, 255);
      final int core = argb(alpha, 255, 232, 170);
      final int outer = argb((alpha * 0.75).toInt(), 240, 130, 40);
      _box(
        Vec3(boom.pos.x, 0.9 + t * 2.2, boom.pos.z),
        r * 1.15,
        r * 0.95,
        r * 1.15,
        game.time * 1.4,
        top: core,
        px: outer,
        nx: outer,
        pz: outer,
        nz: outer,
      );
      _flatQuad(
        boom.pos.x - r,
        boom.pos.z - r,
        boom.pos.x + r,
        boom.pos.z + r,
        0.1,
        argb((alpha * 0.5).toInt(), 255, 170, 70),
      );
    }
  }

  void _drawParticles() {
    for (final Particle p in game.particles) {
      final double k = (p.life / 0.8).clamp(0.0, 1.0);
      final int color = argb((k * 255).toInt(), redOf(p.color),
          greenOf(p.color), blueOf(p.color));
      _box(
        p.pos,
        p.size,
        p.size,
        p.size,
        0,
        top: color,
        px: color,
        nx: color,
        pz: color,
        nz: color,
        drawTop: false,
      );
    }
  }

  /// اللاعب: مجسم بسيط من ورا (رجلين، جسم، كتاف، راس بخوذة، ومسدس).
  void _drawPlayer() {
    final Player p = game.player;
    final double yaw = p.facing;
    final double cs = math.cos(yaw);
    final double sn = math.sin(yaw);
    final double bob = math.sin(p.walkPhase) * 0.06;
    final double swing = math.sin(p.walkPhase) * 0.24;

    int tint(int color) =>
        p.hitFlash > 0.35 ? mixColor(color, 0xFFFFFFFF, 0.6) : color;

    final int body = tint(Pal.playerBody);
    final int skin = tint(Pal.playerHead);

    // نقطة بإحداثيات محلية حوالين اللاعب (lx يمين، lz قدام)
    Vec3 local(double lx, double y, double lz) => Vec3(
          p.pos.x + lx * cs + lz * sn,
          y,
          p.pos.z - lx * sn + lz * cs,
        );

    // الرجلين
    for (int i = 0; i < 2; i++) {
      final double side = i == 0 ? -1.0 : 1.0;
      _box(
        local(0.15 * side, 0.44, swing * side),
        0.26,
        0.88,
        0.3,
        yaw,
        top: shade(body, 0.66),
        px: shade(body, 0.6),
        nx: shade(body, 0.76),
        pz: shade(body, 0.52),
        nz: shade(body, 0.7),
      );
      // الجزمة
      _box(
        local(0.15 * side, 0.09, swing * side + 0.06),
        0.28,
        0.18,
        0.42,
        yaw,
        top: 0xFF23262B,
        px: 0xFF1B1E22,
        nx: 0xFF2A2E33,
        pz: 0xFF16181B,
        nz: 0xFF23262B,
      );
    }

    // الحوض والجسم
    _box(
      local(0, 0.95 + bob, 0),
      0.54,
      0.24,
      0.34,
      yaw,
      top: shade(body, 0.9),
      px: shade(body, 0.7),
      nx: shade(body, 0.85),
      pz: shade(body, 0.62),
      nz: shade(body, 0.8),
    );
    _box(
      local(0, 1.36 + bob, 0),
      0.6,
      0.62,
      0.36,
      yaw,
      top: shade(body, 1.3),
      px: shade(body, 0.9),
      nx: shade(body, 1.08),
      pz: shade(body, 0.74),
      nz: shade(body, 1.0),
    );
    // الكتاف
    _box(
      local(0, 1.63 + bob, 0),
      0.78,
      0.16,
      0.36,
      yaw,
      top: shade(body, 1.4),
      px: shade(body, 1.0),
      nx: shade(body, 1.15),
      pz: shade(body, 0.8),
      nz: shade(body, 1.05),
    );

    // الرقبة والراس والخوذة
    _box(
      local(0, 1.74 + bob, 0),
      0.18,
      0.12,
      0.18,
      yaw,
      top: skin,
      px: shade(skin, 0.85),
      nx: skin,
      pz: shade(skin, 0.75),
      nz: shade(skin, 0.95),
    );
    _box(
      local(0, 1.92 + bob, 0),
      0.36,
      0.36,
      0.34,
      yaw,
      top: shade(skin, 1.1),
      px: shade(skin, 0.85),
      nx: skin,
      pz: shade(skin, 0.7),
      nz: shade(skin, 0.92),
    );
    _box(
      local(0, 2.09 + bob, -0.02),
      0.42,
      0.16,
      0.4,
      yaw,
      top: shade(body, 1.45),
      px: shade(body, 1.1),
      nx: shade(body, 1.2),
      pz: shade(body, 0.9),
      nz: shade(body, 1.05),
    );

    // الدراعات (ماسكة المسدس قدام)
    for (int i = 0; i < 2; i++) {
      final double side = i == 0 ? -1.0 : 1.0;
      _box(
        local(0.3 * side, 1.4 + bob, 0.26),
        0.16,
        0.2,
        0.62,
        yaw,
        top: shade(body, 1.1),
        px: shade(body, 0.85),
        nx: shade(body, 1.0),
        pz: shade(body, 0.7),
        nz: shade(body, 0.92),
      );
    }

    // المسدس والبارد
    _box(
      local(0.16, 1.4 + bob, 0.72),
      0.13,
      0.18,
      0.9,
      yaw,
      top: shade(Pal.playerGun, 1.5),
      px: shade(Pal.playerGun, 1.2),
      nx: shade(Pal.playerGun, 1.2),
      pz: shade(Pal.playerGun, 1.0),
      nz: shade(Pal.playerGun, 1.0),
    );
    _box(
      local(0.16, 1.4 + bob, 1.22),
      0.09,
      0.09,
      0.22,
      yaw,
      top: 0xFF6E7378,
      px: 0xFF5A5F64,
      nx: 0xFF5A5F64,
      pz: 0xFF4A4E52,
      nz: 0xFF4A4E52,
    );
  }

  void _drawEnemies() {
    for (final Enemy e in game.enemies) {
      final double dist = e.pos.distanceTo(cam.pos);
      if (dist > 110) continue;
      final double yaw = e.facing;
      final double fwdX = math.sin(yaw);
      final double fwdZ = math.cos(yaw);
      final double scale = e.kind == 1 ? 1.22 : 1.0;
      final double swing = math.sin(e.walkPhase) * 0.2;
      int body = e.kind == 1 ? Pal.enemyElite : Pal.enemyBody;
      if (e.hitFlash > 0.35) body = mixColor(body, 0xFFFFFFFF, 0.6);
      final int skin = Pal.enemyHead;
      final Vec3 base = e.pos;

      for (int i = 0; i < 2; i++) {
        final double side = i == 0 ? -1 : 1;
        _box(
          base +
              Vec3(fwdX * swing * side - fwdZ * 0.15 * side * scale, 0.42 * scale,
                  fwdZ * swing * side + fwdX * 0.15 * side * scale),
          0.22 * scale,
          0.85 * scale,
          0.28 * scale,
          yaw,
          top: shade(body, 0.65),
          px: shade(body, 0.58),
          nx: shade(body, 0.75),
          pz: shade(body, 0.5),
          nz: shade(body, 0.7),
        );
      }

      _box(
        base + Vec3(0, 1.18 * scale, 0),
        0.6 * scale,
        0.74 * scale,
        0.34 * scale,
        yaw,
        top: shade(body, 1.2),
        px: shade(body, 0.85),
        nx: shade(body, 1.05),
        pz: shade(body, 0.7),
        nz: shade(body, 0.95),
      );

      _box(
        base + Vec3(0, 1.7 * scale, 0),
        0.34 * scale,
        0.34 * scale,
        0.34 * scale,
        yaw,
        top: shade(skin, 1.1),
        px: shade(skin, 0.8),
        nx: skin,
        pz: shade(skin, 0.7),
        nz: shade(skin, 0.9),
      );

      _box(
        base + Vec3(fwdX * 0.55, 1.22 * scale, fwdZ * 0.55),
        0.12,
        0.15,
        0.7,
        yaw,
        top: 0xFF3A3D42,
        px: 0xFF2A2D31,
        nx: 0xFF2A2D31,
        pz: 0xFF23262A,
        nz: 0xFF23262A,
      );
    }
  }

  void _drawCars() {
    for (final Car c in game.cars) {
      final double dist = c.pos.distanceTo(cam.pos);
      if (dist > 105) continue;
      final double yaw = c.facing;
      final double fogT = _fogAt(dist);
      final int body = _fog(c.color, fogT * 0.7);
      final double bob = math.sin(c.wheelPhase * 3) * 0.015;

      _box(
        Vec3(c.pos.x, 0.62 + bob, c.pos.z),
        1.9,
        0.66,
        4.1,
        yaw,
        top: shade(body, 1.15),
        px: shade(body, 0.9),
        nx: shade(body, 0.78),
        pz: shade(body, 0.85),
        nz: shade(body, 0.7),
      );

      // الكابينة
      _box(
        Vec3(c.pos.x - math.sin(yaw) * 0.35, 1.16 + bob, c.pos.z - math.cos(yaw) * 0.35),
        1.62,
        0.62,
        1.9,
        yaw,
        top: _fog(0xFF9FB6C6, fogT),
        px: _fog(0xFF6E8798, fogT),
        nx: _fog(0xFF5C737F, fogT),
        pz: _fog(0xFF8AA6B6, fogT),
        nz: _fog(0xFF7E98A6, fogT),
      );

      if (dist < 55) {
        for (int i = 0; i < 4; i++) {
          final double sx = i.isEven ? -0.86 : 0.86;
          final double sz = i < 2 ? 1.35 : -1.35;
          _box(
            Vec3(
              c.pos.x + sx * math.cos(yaw) + sz * math.sin(yaw),
              0.34,
              c.pos.z - sx * math.sin(yaw) + sz * math.cos(yaw),
            ),
            0.26,
            0.62,
            0.62,
            yaw,
            top: _fog(0xFF202226, fogT),
            px: _fog(0xFF15171A, fogT),
            nx: _fog(0xFF15171A, fogT),
            pz: _fog(0xFF101215, fogT),
            nz: _fog(0xFF101215, fogT),
          );
        }
        // فوانيس
        _box(
          Vec3(
            c.pos.x + math.sin(yaw) * 2.05,
            0.66,
            c.pos.z + math.cos(yaw) * 2.05,
          ),
          1.5,
          0.18,
          0.12,
          yaw,
          top: _fog(0xFFFFF3C4, fogT),
          px: _fog(0xFFFFE9A8, fogT),
          nx: _fog(0xFFFFE9A8, fogT),
          pz: _fog(0xFFFFF3C4, fogT),
          nz: _fog(0xFFFFF3C4, fogT),
          drawTop: false,
        );
      }
    }
  }

  void _drawPeds() {
    final Vec3 camPos = cam.pos;
    for (final Ped p in game.peds) {
      final double dx = p.pos.x - camPos.x;
      final double dz = p.pos.z - camPos.z;
      final double dist2 = dx * dx + dz * dz;
      if (dist2 > 85 * 85) continue;
      if (dx * cam.forward.x + dz * cam.forward.z < -4 && dist2 > 90) continue;
      final double fogT = _fogAt(math.sqrt(dist2));
      final double yaw = p.facing;
      final double swing = math.sin(p.t * 2.2) * 0.18;
      final int body = _fog(p.color, fogT * 0.8);
      final int skin = _fog(Pal.pedSkin, fogT * 0.8);
      final double fwdX = math.sin(yaw);
      final double fwdZ = math.cos(yaw);

      _box(
        Vec3(p.pos.x, World.sidewalkHeight + 0.42, p.pos.z),
        0.42,
        0.84,
        0.28,
        yaw,
        top: shade(body, 1.1),
        px: shade(body, 0.85),
        nx: shade(body, 1.0),
        pz: shade(body, 0.72),
        nz: shade(body, 0.92),
      );
      _box(
        Vec3(p.pos.x + fwdX * swing, World.sidewalkHeight + 1.42, p.pos.z + fwdZ * swing),
        0.32,
        0.32,
        0.3,
        yaw,
        top: shade(skin, 1.1),
        px: shade(skin, 0.8),
        nx: skin,
        pz: shade(skin, 0.7),
        nz: shade(skin, 0.9),
      );
      _box(
        Vec3(p.pos.x, World.sidewalkHeight + 0.22, p.pos.z),
        0.3,
        0.44,
        0.24,
        yaw,
        top: shade(0xFF2E3238, 1.2),
        px: 0xFF2E3238,
        nx: 0xFF33383F,
        pz: 0xFF272B30,
        nz: 0xFF2E3238,
        drawTop: false,
      );
    }
  }

  /// بيحوّل نقطة على الشاشة لنقطة على الأرض (y = 0) — بنستخدمها في اللمس.
  Vec3? screenToGround(Offset p) {
    final double f = cam.focal;
    if (f <= 0) return null;
    final double vx = (p.dx - cam.screenW * 0.5) / f;
    final double vy = -(p.dy - cam.screenH * 0.5) / f;
    final Vec3 dir = (cam.right * vx + cam.up * vy + cam.forward).normalized();
    if (dir.y > -0.02) return null;
    final double t = -cam.pos.y / dir.y;
    if (t < 0.6 || t > 130) return null;
    return cam.pos + dir * t;
  }

  void _drawCrosshair(Canvas canvas, Size size) {
    final Offset c = Offset(size.width * 0.5, size.height * 0.52);
    _paint.shader = null;
    _paint.style = PaintingStyle.stroke;
    _paint.strokeWidth = 1.6;
    _paint.color = const Color(0x99FFFFFF);
    canvas.drawCircle(c, 7, _paint);
    _paint.style = PaintingStyle.fill;
    _paint.color = const Color(0xCCFFFFFF);
    canvas.drawCircle(c, 1.6, _paint);
    if (game.hitMarker > 0.01) {
      _paint.color = Color(argb((game.hitMarker * 220).toInt(), 255, 90, 70));
      _paint.strokeWidth = 2.4;
      _paint.style = PaintingStyle.stroke;
      for (int i = 0; i < 4; i++) {
        final double a = i * math.pi * 0.5 + math.pi * 0.25;
        canvas.drawLine(
          c + Offset(math.cos(a) * 6, math.sin(a) * 6),
          c + Offset(math.cos(a) * 14, math.sin(a) * 14),
          _paint,
        );
      }
      _paint.style = PaintingStyle.fill;
    }
  }
}

// =============================================================================
//  9) الواجهة: الصفحة، الحلقة الرئيسية، الجويستيك، الأزرار، الخريطة، شاشة النهاية.
// =============================================================================

class GamePage extends StatefulWidget {
  const GamePage({super.key, this.game});

  /// ممكن نمرّر حالة جاهزة (بيستخدمها الاختبار)، وإلا اللعبة بتعمل واحدة.
  final Game? game;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> with SingleTickerProviderStateMixin {
  late final Game _game = widget.game ?? Game();
  late final Renderer _renderer = Renderer(_game);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _holding = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    double dt = (elapsed - _last).inMicroseconds / 1000000.0;
    _last = elapsed;
    if (dt <= 0 || dt > 0.4) dt = 0.016;
    _game.update(dt);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _game.dispose();
    super.dispose();
  }

  void _pointerDown(PointerDownEvent e) {
    final Vec3? hit = _renderer.screenToGround(e.localPosition);
    if (hit == null) return;
    _holding = true;
    _game.tapWorld(hit);
  }

  void _pointerMove(PointerMoveEvent e) {
    if (!_holding) return;
    final Vec3? hit = _renderer.screenToGround(e.localPosition);
    if (hit != null) _game.tapWorld(hit);
  }

  void _pointerUp(PointerEvent e) {
    if (!_holding) return;
    _holding = false;
    _game.releaseTap();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = Size(constraints.maxWidth, constraints.maxHeight);
        final double s = (constraints.maxHeight / 430.0).clamp(0.62, 1.4);
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            RepaintBoundary(
              child: CustomPaint(
                painter: GamePainter(_renderer),
                size: size,
              ),
            ),
            Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _pointerDown,
              onPointerMove: _pointerMove,
              onPointerUp: _pointerUp,
              onPointerCancel: _pointerUp,
            ),
            AnimatedBuilder(
              animation: _game,
              builder: (BuildContext context, Widget? child) =>
                  _buildHud(size, s),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHud(Size size, double s) {
    final Game g = _game;
    final Player p = g.player;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (g.damageFlash > 0.01)
          Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(
                color: Color.fromARGB(
                    (g.damageFlash * 90).toInt().clamp(0, 255), 190, 30, 30),
              ),
            ),
          ),
        Positioned(
          left: 12 * s,
          top: 10 * s,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _panel(
                s,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _label('الصحة', s, Pal.hudDim),
                    SizedBox(width: 8 * s),
                    _healthBar(120 * s, s, p.health / Player.maxHealth),
                    SizedBox(width: 8 * s),
                    _label('${p.health.round()}', s, Pal.hudText, bold: true),
                  ],
                ),
              ),
              SizedBox(height: 6 * s),
              _panel(
                s,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _label('الذخيرة', s, Pal.hudDim),
                    SizedBox(width: 6 * s),
                    _label(
                      p.reloading ? 'تعبئة...' : '${p.ammo}/${Player.magSize}',
                      s,
                      p.reloading ? Pal.accent : Pal.hudText,
                      bold: true,
                    ),
                    SizedBox(width: 14 * s),
                    _label('قنابل', s, Pal.hudDim),
                    SizedBox(width: 6 * s),
                    _label('${p.bombs}', s, Pal.hudText, bold: true),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 10 * s,
          left: 0,
          right: 0,
          child: Center(
            child: _panel(
              s,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _label('الموجة', s, Pal.hudDim),
                  SizedBox(width: 6 * s),
                  _label('${g.wave}', s, Pal.hudText, bold: true),
                  SizedBox(width: 14 * s),
                  _label('أعداء', s, Pal.hudDim),
                  SizedBox(width: 6 * s),
                  _label('${g.enemiesLeft}', s, Pal.danger, bold: true),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 12 * s,
          top: 10 * s,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              _panel(s, _label('النقاط ${g.score}', s, Pal.accent, bold: true)),
              SizedBox(height: 6 * s),
              SizedBox(
                width: 92 * s,
                height: 92 * s,
                child: CustomPaint(painter: MinimapPainter(g)),
              ),
            ],
          ),
        ),
        Positioned(
          left: 16 * s,
          bottom: 14 * s,
          child: Joystick(size: 132 * s, onChanged: g.setMoveInput),
        ),
        Positioned(
          right: 16 * s,
          bottom: 14 * s,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              ActionButton(
                label: 'تعبئة',
                size: 62 * s,
                color: Pal.reloadBtn,
                onTap: g.reload,
              ),
              SizedBox(width: 12 * s),
              ActionButton(
                label: 'قنبلة',
                size: 68 * s,
                color: Pal.bombBtn,
                onTap: g.throwBomb,
                enabled: p.bombs > 0,
              ),
              SizedBox(width: 12 * s),
              ActionButton(
                label: 'نار',
                size: 92 * s,
                color: Pal.fireBtn,
                onHold: g.setFiring,
              ),
            ],
          ),
        ),
        if (g.isOver) Positioned.fill(child: _gameOver(s)),
      ],
    );
  }

  Widget _panel(double s, Widget child) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 6 * s),
      decoration: BoxDecoration(
        color: const Color(0xCC0B1017),
        borderRadius: BorderRadius.circular(10 * s),
        border: Border.all(color: const Color(0xFF3A4756), width: 1),
      ),
      child: child,
    );
  }

  Widget _label(String text, double s, int color, {bool bold = false}) {
    return Text(
      text,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        color: Color(color),
        fontSize: 13 * s,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        height: 1.1,
      ),
    );
  }

  Widget _healthBar(double width, double s, double value) {
    final double v = value.clamp(0.0, 1.0);
    final int color = v > 0.55
        ? 0xFF57D1A3
        : (v > 0.25 ? 0xFFE0A63B : 0xFFE0574B);
    return Container(
      width: width,
      height: 10 * s,
      decoration: BoxDecoration(
        color: const Color(0xFF1A222C),
        borderRadius: BorderRadius.circular(5 * s),
        border: Border.all(color: const Color(0xFF3A4756), width: 1),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v,
          child: Container(
            decoration: BoxDecoration(
              color: Color(color),
              borderRadius: BorderRadius.circular(5 * s),
            ),
          ),
        ),
      ),
    );
  }

  Widget _gameOver(double s) {
    final Game g = _game;
    return ColoredBox(
      color: const Color(0xC705080C),
      child: Center(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 26 * s, vertical: 18 * s),
          decoration: BoxDecoration(
            color: const Color(0xF00E141B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF3A4756), width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'انتهت اللعبة',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  color: Color(Pal.danger),
                  fontSize: 26 * s,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 10 * s),
              Text(
                'النقاط: ${g.score}',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  color: Color(Pal.hudText),
                  fontSize: 16 * s,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 4 * s),
              Text(
                'الموجة ${g.wave}  ·  ${g.kills} قتلة',
                textDirection: TextDirection.rtl,
                style: TextStyle(color: Color(Pal.hudDim), fontSize: 13 * s),
              ),
              SizedBox(height: 16 * s),
              GestureDetector(
                onTap: g.restart,
                child: Container(
                  padding: EdgeInsets.symmetric(
                      horizontal: 26 * s, vertical: 11 * s),
                  decoration: BoxDecoration(
                    color: Color(Pal.accent),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'العب تاني',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      color: const Color(0xFF06231A),
                      fontSize: 17 * s,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GamePainter extends CustomPainter {
  GamePainter(this.renderer) : super(repaint: renderer.game);

  final Renderer renderer;

  @override
  void paint(Canvas canvas, Size size) {
    renderer.paint(canvas, size);
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) =>
      oldDelegate.renderer != renderer;
}

/// الجويستيك: دايرة بتسحب جواها والاتجاه بيتحول لحركة.
class Joystick extends StatefulWidget {
  const Joystick({super.key, required this.size, required this.onChanged});

  final double size;
  final ValueChanged<Offset> onChanged;

  @override
  State<Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<Joystick> {
  Offset _knob = Offset.zero;

  void _update(Offset local) {
    final double r = widget.size * 0.5;
    final double maxR = r * 0.6;
    Offset d = local - Offset(r, r);
    final double len = d.distance;
    if (len > maxR && len > 0.001) d = d * (maxR / len);
    setState(() => _knob = d);
    widget.onChanged(Offset(d.dx / maxR, d.dy / maxR));
  }

  void _reset() {
    setState(() => _knob = Offset.zero);
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final double knobSize = widget.size * 0.42;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (DragStartDetails d) => _update(d.localPosition),
        onPanUpdate: (DragUpdateDetails d) => _update(d.localPosition),
        onPanEnd: (DragEndDetails d) => _reset(),
        onPanCancel: _reset,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x33101820),
            border: Border.all(color: const Color(0x663A4756), width: 2),
          ),
          child: Center(
            child: Transform.translate(
              offset: _knob,
              child: Container(
                width: knobSize,
                height: knobSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xE61B2733),
                  border: Border.all(
                      color: const Color(0x99A7B6C4), width: 2.5),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(color: Color(0x66000000), blurRadius: 8),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: knobSize * 0.34,
                    height: knobSize * 0.34,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xCC57D1A3),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر دايرة: [onTap] للمرة الواحدة، و[onHold] للضغط المستمر (زي النار).
class ActionButton extends StatelessWidget {
  const ActionButton({
    super.key,
    required this.label,
    required this.color,
    required this.size,
    this.onTap,
    this.onHold,
    this.enabled = true,
  });

  final String label;
  final int color;
  final double size;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onHold;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (PointerDownEvent e) {
        if (!enabled) return;
        if (onHold != null) onHold!(true);
        if (onTap != null) onTap!();
      },
      onPointerUp: (PointerUpEvent e) {
        if (onHold != null) onHold!(false);
      },
      onPointerCancel: (PointerCancelEvent e) {
        if (onHold != null) onHold!(false);
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color(enabled ? color : 0xFF3A4149),
          border: Border.all(color: const Color(0x55FFFFFF), width: 2),
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Color(0x77000000), blurRadius: 10),
          ],
        ),
        child: Center(
          child: Text(
            label,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: size * 0.26,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

/// خريطة صغيرة بتوريك مكانك ومكان الأعداء والعربيات.
class MinimapPainter extends CustomPainter {
  MinimapPainter(this.game);

  final Game game;

  @override
  void paint(Canvas canvas, Size size) {
    final double sc = size.width / World.size;
    final Rect rect = Offset.zero & size;
    final RRect rr = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    final Paint p = Paint()..isAntiAlias = false;
    canvas.save();
    canvas.clipRRect(rr);
    p.color = const Color(0xFF121A22);
    canvas.drawRect(rect, p);

    p.color = const Color(0xFF39424C);
    for (int iz = 0; iz < World.rows; iz++) {
      if (iz == World.riverRow) continue;
      for (int ix = 0; ix < World.cols; ix++) {
        canvas.drawRect(
          Rect.fromLTWH(World.blockStart(ix) * sc, World.blockStart(iz) * sc,
              World.blockSize * sc, World.blockSize * sc),
          p,
        );
      }
    }

    p.color = const Color(0xFF2E6E8C);
    canvas.drawRect(
      Rect.fromLTWH(0, World.riverZ0 * sc, size.width,
          (World.riverZ1 - World.riverZ0) * sc),
      p,
    );

    p.color = const Color(0xFF9AA3AC);
    for (final Rect b in game.world.bridges) {
      canvas.drawRect(
        Rect.fromLTWH(b.left * sc, b.top * sc, b.width * sc, b.height * sc),
        p,
      );
    }

    p.color = const Color(0x99E2E8EE);
    for (final Car c in game.cars) {
      canvas.drawRect(
        Rect.fromLTWH(c.pos.x * sc - 1, c.pos.z * sc - 1, 2, 2),
        p,
      );
    }

    p.color = const Color(0xFFFF5B4A);
    for (final Enemy e in game.enemies) {
      canvas.drawCircle(Offset(e.pos.x * sc, e.pos.z * sc), 2.3, p);
    }

    p.color = const Color(0xFF57D1A3);
    canvas.drawCircle(
        Offset(game.player.pos.x * sc, game.player.pos.z * sc), 3.1, p);
    canvas.restore();

    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFF3A4756);
    canvas.drawRRect(rr, stroke);
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) => true;
}