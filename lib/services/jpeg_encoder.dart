import 'dart:math' as math;
import 'dart:typed_data';

/// 极简基线 JPEG 编码器（Baseline DCT，4:4:4 无子采样）。
///
/// 用途：Flutter 的 `dart:ui` 只能把 `ui.Image` 编码为 PNG（没有 JPEG 编码器），
/// 而 PDF 内嵌整页图片最高效、最通用的做法是 JPEG（DCTDecode）。
/// 为了在不引入任何第三方依赖的前提下导出成绩单 PDF，这里实现一个
/// “够用就好”的基线 JPEG 编码器：
///
/// - 标准亮度 / 色度量化表 + 标准 Huffman 表（ITU-T T.81 Annex K），
///   任何 PDF 阅读器、图片查看器都能解码；
/// - 4:4:4 不做色度子采样（文字边缘更清晰，代价是体积略大）；
/// - 只依赖 `dart:typed_data`，可在 Windows / Android 上运行。
///
/// 输入为 RGBA8888（`ui.ImageByteFormat.rawRgba` 的字节序）。
class JpegEncoder {
  JpegEncoder._();

  /// 把 RGBA8888 像素编码为 JPEG 字节流。
  ///
  /// [quality] 取 1–100，默认 85（成绩单文字较多，85 已能保证清晰）。
  static Uint8List encodeRgba(
    Uint8List rgba,
    int width,
    int height, {
    int quality = 85,
    int backgroundR = 255,
    int backgroundG = 255,
    int backgroundB = 255,
  }) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('图片宽高必须大于 0');
    }
    if (rgba.length < width * height * 4) {
      throw ArgumentError('RGBA 数据长度不足：${rgba.length} < ${width * height * 4}');
    }
    final q = quality.clamp(1, 100);
    final lumaQuant = _scaleQuant(_quantLuma, q);
    final chromaQuant = _scaleQuant(_quantChroma, q);

    final pixelCount = width * height;
    final yPlane = Uint8List(pixelCount);
    final cbPlane = Uint8List(pixelCount);
    final crPlane = Uint8List(pixelCount);
    for (var i = 0; i < pixelCount; i++) {
      final offset = i * 4;
      final alpha = rgba[offset + 3];
      var r = rgba[offset];
      var g = rgba[offset + 1];
      var b = rgba[offset + 2];
      if (alpha != 255) {
        // 半透明像素按白底合成，避免 PDF 中出现黑色杂边。
        final a = alpha / 255.0;
        r = (r * a + backgroundR * (1 - a)).round().clamp(0, 255);
        g = (g * a + backgroundG * (1 - a)).round().clamp(0, 255);
        b = (b * a + backgroundB * (1 - a)).round().clamp(0, 255);
      }
      yPlane[i] = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
      cbPlane[i] = (-0.168736 * r - 0.331264 * g + 0.5 * b + 128).round().clamp(
        0,
        255,
      );
      crPlane[i] = (0.5 * r - 0.418688 * g - 0.081312 * b + 128).round().clamp(
        0,
        255,
      );
    }

    final out = BytesBuilder(copy: false);
    // SOI / EOI 是独立标记，不带长度字段，必须直接写入两个字节。
    out.addByte(0xFF);
    out.addByte(0xD8);
    _marker(out, 0xE0, <int>[
      0x4A, 0x46, 0x49, 0x46, 0x00, // 'JFIF\0'
      0x01, 0x01, // version 1.1
      0x00, // aspect ratio units
      0x00, 0x01, 0x00, 0x01, // density 1x1
      0x00, 0x00, // no thumbnail
    ]);

    // DQT：亮度表 0、色度表 1（量化表按 zigzag 顺序写入）
    final dqt = BytesBuilder(copy: false)..addByte(0x00);
    for (final index in _zigzag) {
      dqt.addByte(lumaQuant[index]);
    }
    dqt.addByte(0x01);
    for (final index in _zigzag) {
      dqt.addByte(chromaQuant[index]);
    }
    _marker(out, 0xDB, dqt.takeBytes());

    // SOF0：3 个分量，均为 1×1 采样（4:4:4）
    _marker(out, 0xC0, <int>[
      0x08, // precision
      (height >> 8) & 0xFF, height & 0xFF,
      (width >> 8) & 0xFF, width & 0xFF,
      0x03, // components
      0x01, 0x11, 0x00, // Y, H=1 V=1, quant table 0
      0x02, 0x11, 0x01, // Cb, quant table 1
      0x03, 0x11, 0x01, // Cr, quant table 1
    ]);

    // DHT：4 张标准 Huffman 表（DC/AC × 亮度/色度）
    final dht = BytesBuilder(copy: false);
    void addTable(int classAndId, List<int> bits, List<int> values) {
      dht.addByte(classAndId);
      dht.add(bits);
      dht.add(values);
    }

    addTable(0x00, _bitsDcLuma, _valuesDcLuma);
    addTable(0x10, _bitsAcLuma, _valuesAcLuma);
    addTable(0x01, _bitsDcChroma, _valuesDcChroma);
    addTable(0x11, _bitsAcChroma, _valuesAcChroma);
    _marker(out, 0xC4, dht.takeBytes());

    // SOS
    _marker(out, 0xDA, <int>[
      0x03, // components
      0x01, 0x00, // Y: DC table 0, AC table 0
      0x02, 0x11, // Cb: DC 1, AC 1
      0x03, 0x11, // Cr: DC 1, AC 1
      0x00, 0x3F, 0x00, // Ss=0, Se=63, Ah/Al=0
    ]);

    final dcLuma = _HuffmanTable(_bitsDcLuma, _valuesDcLuma);
    final acLuma = _HuffmanTable(_bitsAcLuma, _valuesAcLuma);
    final dcChroma = _HuffmanTable(_bitsDcChroma, _valuesDcChroma);
    final acChroma = _HuffmanTable(_bitsAcChroma, _valuesAcChroma);

    final writer = _BitWriter();
    final block = Float64List(64);
    final temp = Float64List(64);
    final coefficients = Int32List(64);
    final blocksPerLine = (width + 7) >> 3;
    final blocksPerColumn = (height + 7) >> 3;
    var dcY = 0;
    var dcCb = 0;
    var dcCr = 0;

    for (var by = 0; by < blocksPerColumn; by++) {
      for (var bx = 0; bx < blocksPerLine; bx++) {
        _readBlock(yPlane, width, height, bx, by, block);
        _forwardDct(block, temp);
        _quantize(block, lumaQuant, coefficients);
        dcY = _encodeBlock(writer, coefficients, dcY, dcLuma, acLuma);

        _readBlock(cbPlane, width, height, bx, by, block);
        _forwardDct(block, temp);
        _quantize(block, chromaQuant, coefficients);
        dcCb = _encodeBlock(writer, coefficients, dcCb, dcChroma, acChroma);

        _readBlock(crPlane, width, height, bx, by, block);
        _forwardDct(block, temp);
        _quantize(block, chromaQuant, coefficients);
        dcCr = _encodeBlock(writer, coefficients, dcCr, dcChroma, acChroma);
      }
    }
    writer.flush();
    out.add(writer.takeBytes());
    out.addByte(0xFF);
    out.addByte(0xD9); // EOI
    return out.takeBytes();
  }

  // ---------------------------------------------------------------------------
  // 熵编码
  // ---------------------------------------------------------------------------

  static int _encodeBlock(
    _BitWriter writer,
    Int32List coefficients,
    int previousDc,
    _HuffmanTable dcTable,
    _HuffmanTable acTable,
  ) {
    final dc = coefficients[0];
    final diff = dc - previousDc;
    final dcCategory = _category(diff);
    writer.writeBits(dcTable.codeOf(dcCategory), dcTable.lengthOf(dcCategory));
    if (dcCategory > 0) {
      writer.writeBits(diff < 0 ? diff - 1 : diff, dcCategory);
    }
    var run = 0;
    for (var k = 1; k < 64; k++) {
      final value = coefficients[k];
      if (value == 0) {
        run++;
        continue;
      }
      while (run > 15) {
        writer.writeBits(acTable.codeOf(0xF0), acTable.lengthOf(0xF0));
        run -= 16;
      }
      final category = _category(value);
      final symbol = (run << 4) | category;
      writer.writeBits(acTable.codeOf(symbol), acTable.lengthOf(symbol));
      writer.writeBits(value < 0 ? value - 1 : value, category);
      run = 0;
    }
    if (run > 0) {
      writer.writeBits(acTable.codeOf(0x00), acTable.lengthOf(0x00));
    }
    return dc;
  }

  /// 幅值所需的二进制位数（0 单独一类）。
  static int _category(int value) {
    var v = value < 0 ? -value : value;
    var bits = 0;
    while (v != 0) {
      bits++;
      v >>= 1;
    }
    return bits;
  }

  // ---------------------------------------------------------------------------
  // DCT 与量化
  // ---------------------------------------------------------------------------

  /// C[u][x] = 0.5 · c(u) · cos((2x+1)·u·π/16)，c(0)=1/√2。
  static final Float64List _cosTable = _buildCosTable();

  static Float64List _buildCosTable() {
    final table = Float64List(64);
    for (var u = 0; u < 8; u++) {
      final factor = u == 0 ? 1 / math.sqrt2 : 1.0;
      for (var x = 0; x < 8; x++) {
        table[u * 8 + x] =
            0.5 * factor * math.cos((2 * x + 1) * u * math.pi / 16);
      }
    }
    return table;
  }

  static void _forwardDct(Float64List block, Float64List temp) {
    final cos = _cosTable;
    for (var y = 0; y < 8; y++) {
      final rowOffset = y * 8;
      for (var u = 0; u < 8; u++) {
        final cosOffset = u * 8;
        var sum = 0.0;
        for (var x = 0; x < 8; x++) {
          sum += block[rowOffset + x] * cos[cosOffset + x];
        }
        temp[rowOffset + u] = sum;
      }
    }
    for (var u = 0; u < 8; u++) {
      for (var v = 0; v < 8; v++) {
        final cosOffset = v * 8;
        var sum = 0.0;
        for (var y = 0; y < 8; y++) {
          sum += temp[y * 8 + u] * cos[cosOffset + y];
        }
        block[v * 8 + u] = sum;
      }
    }
  }

  static void _quantize(
    Float64List block,
    Int32List quantTable,
    Int32List output,
  ) {
    for (var i = 0; i < 64; i++) {
      final natural = _zigzag[i];
      final divisor = quantTable[natural];
      output[i] = (block[natural] / divisor).round();
    }
  }

  static void _readBlock(
    Uint8List plane,
    int width,
    int height,
    int blockX,
    int blockY,
    Float64List block,
  ) {
    final baseX = blockX << 3;
    final baseY = blockY << 3;
    for (var y = 0; y < 8; y++) {
      var sy = baseY + y;
      if (sy >= height) sy = height - 1;
      final rowOffset = sy * width;
      for (var x = 0; x < 8; x++) {
        var sx = baseX + x;
        if (sx >= width) sx = width - 1;
        block[y * 8 + x] = plane[rowOffset + sx] - 128.0;
      }
    }
  }

  static Int32List _scaleQuant(List<int> table, int quality) {
    final scale = quality < 50 ? 5000 ~/ quality : 200 - quality * 2;
    final result = Int32List(64);
    for (var i = 0; i < 64; i++) {
      final value = ((table[i] * scale + 50) ~/ 100).clamp(1, 255);
      result[i] = value;
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // 文件结构
  // ---------------------------------------------------------------------------

  static void _marker(BytesBuilder out, int marker, List<int> payload) {
    out.addByte(0xFF);
    out.addByte(marker);
    final length = payload.length + 2;
    out.addByte((length >> 8) & 0xFF);
    out.addByte(length & 0xFF);
    out.add(payload);
  }

  // ---------------------------------------------------------------------------
  // 常量表（ITU-T T.81 / JFIF）
  // ---------------------------------------------------------------------------

  /// zigzag 扫描顺序：把自然顺序的 8×8 系数块映射到一维。
  static const List<int> _zigzag = <int>[
    0, 1, 8, 16, 9, 2, 3, 10, //
    17, 24, 32, 25, 18, 11, 4, 5,
    12, 19, 26, 33, 40, 48, 41, 34,
    27, 20, 13, 6, 7, 14, 21, 28,
    35, 42, 49, 56, 57, 50, 43, 36,
    29, 22, 15, 23, 30, 37, 44, 51,
    58, 59, 52, 45, 38, 31, 39, 46,
    53, 60, 61, 54, 47, 55, 62, 63,
  ];

  static const List<int> _quantLuma = <int>[
    16, 11, 10, 16, 24, 40, 51, 61, //
    12, 12, 14, 19, 26, 58, 60, 55,
    14, 13, 16, 24, 40, 57, 69, 56,
    14, 17, 22, 29, 51, 87, 80, 62,
    18, 22, 37, 56, 68, 109, 103, 77,
    24, 35, 55, 64, 81, 104, 113, 92,
    49, 64, 78, 87, 103, 121, 120, 101,
    72, 92, 95, 98, 112, 100, 103, 99,
  ];

  static const List<int> _quantChroma = <int>[
    17, 18, 24, 47, 99, 99, 99, 99, //
    18, 21, 26, 66, 99, 99, 99, 99,
    24, 26, 56, 99, 99, 99, 99, 99,
    47, 66, 99, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99,
  ];

  static const List<int> _bitsDcLuma = <int>[
    0,
    1,
    5,
    1,
    1,
    1,
    1,
    1,
    1,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
  ];
  static const List<int> _valuesDcLuma = <int>[
    0,
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
  ];

  static const List<int> _bitsDcChroma = <int>[
    0,
    3,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    0,
    0,
    0,
    0,
    0,
  ];
  static const List<int> _valuesDcChroma = <int>[
    0,
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
  ];

  static const List<int> _bitsAcLuma = <int>[
    0,
    2,
    1,
    3,
    3,
    2,
    4,
    3,
    5,
    5,
    4,
    4,
    0,
    0,
    1,
    0x7D,
  ];
  static const List<int> _valuesAcLuma = <int>[
    0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12, //
    0x21, 0x31, 0x41, 0x06, 0x13, 0x51, 0x61, 0x07,
    0x22, 0x71, 0x14, 0x32, 0x81, 0x91, 0xA1, 0x08,
    0x23, 0x42, 0xB1, 0xC1, 0x15, 0x52, 0xD1, 0xF0,
    0x24, 0x33, 0x62, 0x72, 0x82, 0x09, 0x0A, 0x16,
    0x17, 0x18, 0x19, 0x1A, 0x25, 0x26, 0x27, 0x28,
    0x29, 0x2A, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39,
    0x3A, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48, 0x49,
    0x4A, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59,
    0x5A, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69,
    0x6A, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x79,
    0x7A, 0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89,
    0x8A, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98,
    0x99, 0x9A, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7,
    0xA8, 0xA9, 0xAA, 0xB2, 0xB3, 0xB4, 0xB5, 0xB6,
    0xB7, 0xB8, 0xB9, 0xBA, 0xC2, 0xC3, 0xC4, 0xC5,
    0xC6, 0xC7, 0xC8, 0xC9, 0xCA, 0xD2, 0xD3, 0xD4,
    0xD5, 0xD6, 0xD7, 0xD8, 0xD9, 0xDA, 0xE1, 0xE2,
    0xE3, 0xE4, 0xE5, 0xE6, 0xE7, 0xE8, 0xE9, 0xEA,
    0xF1, 0xF2, 0xF3, 0xF4, 0xF5, 0xF6, 0xF7, 0xF8,
    0xF9, 0xFA,
  ];

  static const List<int> _bitsAcChroma = <int>[
    0,
    2,
    1,
    2,
    4,
    4,
    3,
    4,
    7,
    5,
    4,
    4,
    0,
    1,
    2,
    0x77,
  ];
  static const List<int> _valuesAcChroma = <int>[
    0x00, 0x01, 0x02, 0x03, 0x11, 0x04, 0x05, 0x21, //
    0x31, 0x06, 0x12, 0x41, 0x51, 0x07, 0x61, 0x71,
    0x13, 0x22, 0x32, 0x81, 0x08, 0x14, 0x42, 0x91,
    0xA1, 0xB1, 0xC1, 0x09, 0x23, 0x33, 0x52, 0xF0,
    0x15, 0x62, 0x72, 0xD1, 0x0A, 0x16, 0x24, 0x34,
    0xE1, 0x25, 0xF1, 0x17, 0x18, 0x19, 0x1A, 0x26,
    0x27, 0x28, 0x29, 0x2A, 0x35, 0x36, 0x37, 0x38,
    0x39, 0x3A, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48,
    0x49, 0x4A, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58,
    0x59, 0x5A, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68,
    0x69, 0x6A, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78,
    0x79, 0x7A, 0x82, 0x83, 0x84, 0x85, 0x86, 0x87,
    0x88, 0x89, 0x8A, 0x92, 0x93, 0x94, 0x95, 0x96,
    0x97, 0x98, 0x99, 0x9A, 0xA2, 0xA3, 0xA4, 0xA5,
    0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xB2, 0xB3, 0xB4,
    0xB5, 0xB6, 0xB7, 0xB8, 0xB9, 0xBA, 0xC2, 0xC3,
    0xC4, 0xC5, 0xC6, 0xC7, 0xC8, 0xC9, 0xCA, 0xD2,
    0xD3, 0xD4, 0xD5, 0xD6, 0xD7, 0xD8, 0xD9, 0xDA,
    0xE2, 0xE3, 0xE4, 0xE5, 0xE6, 0xE7, 0xE8, 0xE9,
    0xEA, 0xF2, 0xF3, 0xF4, 0xF5, 0xF6, 0xF7, 0xF8,
    0xF9, 0xFA,
  ];
}

/// 由标准 Huffman 表（BITS/HUFFVAL）生成的码表。
class _HuffmanTable {
  _HuffmanTable(List<int> bits, List<int> values) {
    _codes = List<int>.filled(256, 0);
    _lengths = List<int>.filled(256, 0);
    var code = 0;
    var index = 0;
    for (var length = 1; length <= 16; length++) {
      for (var i = 0; i < bits[length - 1]; i++) {
        final symbol = values[index++];
        _codes[symbol] = code;
        _lengths[symbol] = length;
        code++;
      }
      code <<= 1;
    }
  }

  late final List<int> _codes;
  late final List<int> _lengths;

  int codeOf(int symbol) => _codes[symbol];

  int lengthOf(int symbol) => _lengths[symbol];
}

/// 按位写入并在 0xFF 后插入 0x00（JPEG 字节填充规则）。
class _BitWriter {
  final BytesBuilder _out = BytesBuilder(copy: false);
  int _buffer = 0;
  int _bits = 0;

  void writeBits(int value, int count) {
    for (var i = count - 1; i >= 0; i--) {
      _buffer = (_buffer << 1) | ((value >> i) & 1);
      _bits++;
      if (_bits == 8) {
        _emit(_buffer & 0xFF);
        _buffer = 0;
        _bits = 0;
      }
    }
  }

  void _emit(int byte) {
    _out.addByte(byte);
    if (byte == 0xFF) {
      _out.addByte(0x00);
    }
  }

  void flush() {
    if (_bits == 0) return;
    final remaining = 8 - _bits;
    // 标准要求末尾补齐 1 位
    _buffer = (_buffer << remaining) | ((1 << remaining) - 1);
    _emit(_buffer & 0xFF);
    _buffer = 0;
    _bits = 0;
  }

  Uint8List takeBytes() => _out.takeBytes();
}
