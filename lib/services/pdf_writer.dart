import 'dart:convert';
import 'dart:typed_data';

/// 单页图片内容（JPEG + 像素尺寸）。
class _PdfImagePage {
  const _PdfImagePage({
    required this.jpeg,
    required this.width,
    required this.height,
  });

  final Uint8List jpeg;
  final int width;
  final int height;
}

/// 零依赖 PDF 生成器：每页嵌入一张 JPEG（`/Filter /DCTDecode`）。
///
/// 之所以自己写而不引入 `pdf` 包：课程设计要求“不新增第三方依赖”，
/// 而一个“每页一张整页图片”的 PDF 结构非常简单：
///
/// ```text
/// %PDF-1.4
/// 1 0 obj  << /Type /Catalog /Pages 2 0 R >>
/// 2 0 obj  << /Type /Pages /Kids [3 0 R 6 0 R ...] /Count N >>
/// 3 0 obj  << /Type /Page /Parent 2 0 R /MediaBox [0 0 595.28 841.89]
///             /Resources << /XObject << /Im0 5 0 R >> >>
///             /Contents 4 0 R >>
/// 4 0 obj  << /Length ... >> stream ... q ... /Im0 Do Q ... endstream
/// 5 0 obj  << /Type /XObject /Subtype /Image /Width w /Height h
///             /ColorSpace /DeviceRGB /BitsPerComponent 8
///             /Filter /DCTDecode /Length n >> stream <jpeg> endstream
/// ... xref / trailer / startxref / %%EOF
/// ```
///
/// 交叉引用表（xref）按字节偏移写入，保证 Adobe / 浏览器 / 系统阅读器
/// 都能正确打开。
class PdfWriter {
  PdfWriter({
    this.pageWidth = 595.28,
    this.pageHeight = 841.89,
    this.title = '学生成绩单',
    this.author = '学生成绩管理系统',
  });

  /// A4 纵向页面尺寸（单位：pt，1pt = 1/72 inch）。
  final double pageWidth;
  final double pageHeight;
  final String title;
  final String author;

  final List<_PdfImagePage> _pages = <_PdfImagePage>[];

  /// 已加入的页数。
  int get pageCount => _pages.length;

  /// 追加一页：整页铺满 JPEG 图片。
  void addJpegPage(Uint8List jpeg, {required int width, required int height}) {
    if (jpeg.isEmpty) {
      throw ArgumentError('JPEG 数据不能为空');
    }
    if (width <= 0 || height <= 0) {
      throw ArgumentError('图片尺寸必须大于 0');
    }
    _pages.add(_PdfImagePage(jpeg: jpeg, width: width, height: height));
  }

  /// 生成 PDF 字节流。
  Uint8List build() {
    if (_pages.isEmpty) {
      throw StateError('PDF 至少需要一页');
    }
    final objects =
        2 + _pages.length * 3; // catalog + pages + (page+content+image) × N
    final out = BytesBuilder(copy: false);
    final offsets = List<int>.filled(objects + 1, 0);

    void writeObject(int number, String dictionary, {Uint8List? stream}) {
      offsets[number] = out.length;
      out.add(ascii.encode('$number 0 obj\n'));
      out.add(ascii.encode(dictionary));
      if (stream != null) {
        out.add(ascii.encode('\nstream\n'));
        out.add(stream);
        out.add(ascii.encode('\nendstream'));
      }
      out.add(ascii.encode('\nendobj\n'));
    }

    out.add(ascii.encode('%PDF-1.4\n'));
    // 二进制标记：提示阅读器本文件含二进制数据
    out.add(const <int>[0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

    final kids = <String>[];
    for (var i = 0; i < _pages.length; i++) {
      kids.add('${3 + i * 3} 0 R');
    }
    writeObject(1, '<< /Type /Catalog /Pages 2 0 R >>');
    writeObject(
      2,
      '<< /Type /Pages /Kids [${kids.join(' ')}] /Count ${_pages.length} >>',
    );

    for (var i = 0; i < _pages.length; i++) {
      final page = _pages[i];
      final pageObj = 3 + i * 3;
      final contentObj = pageObj + 1;
      final imageObj = pageObj + 2;
      writeObject(
        pageObj,
        '<< /Type /Page /Parent 2 0 R '
        '/MediaBox [0 0 ${_num(pageWidth)} ${_num(pageHeight)}] '
        '/Resources << /XObject << /Im0 $imageObj 0 R >> >> '
        '/Contents $contentObj 0 R >>',
      );
      final content = ascii.encode(
        'q\n${_num(pageWidth)} 0 0 ${_num(pageHeight)} 0 0 cm\n/Im0 Do\nQ\n',
      );
      writeObject(
        contentObj,
        '<< /Length ${content.length} >>',
        stream: content,
      );
      writeObject(
        imageObj,
        '<< /Type /XObject /Subtype /Image '
        '/Width ${page.width} /Height ${page.height} '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 '
        '/Filter /DCTDecode /Length ${page.jpeg.length} >>',
        stream: page.jpeg,
      );
    }

    final xrefOffset = out.length;
    final xref = StringBuffer()
      ..write('xref\n')
      ..write('0 ${objects + 1}\n')
      ..write('0000000000 65535 f \n');
    for (var number = 1; number <= objects; number++) {
      xref.write('${offsets[number].toString().padLeft(10, '0')} 00000 n \n');
    }
    xref.write('trailer\n');
    xref.write(
      '<< /Size ${objects + 1} /Root 1 0 R /Info ${objects + 1} 0 R >>\n',
    );
    xref.write('startxref\n$xrefOffset\n');
    xref.write('%%EOF\n');
    out.add(ascii.encode(xref.toString()));

    // Info 字典（对象号 = objects + 1）
    final infoOffset = out.length;
    final info =
        '<< /Title ${_pdfText(title)} '
        '/Author ${_pdfText(author)} '
        '/Producer ${_pdfText('$author PdfWriter')} '
        '/CreationDate (D:${_pdfDate(DateTime.now())}) >>';
    out.add(ascii.encode('${objects + 1} 0 obj\n$info\nendobj\n'));
    // Info 也写入 xref：追加一节增量 xref，保持标准阅读器兼容。
    final infoXref = out.length;
    final infoXrefText = StringBuffer()
      ..write('xref\n')
      ..write('${objects + 1} 1\n')
      ..write('${infoOffset.toString().padLeft(10, '0')} 00000 n \n')
      ..write('trailer\n')
      ..write(
        '<< /Size ${objects + 2} /Root 1 0 R /Info ${objects + 1} 0 R '
        '/Prev $xrefOffset >>\n',
      )
      ..write('startxref\n$infoXref\n')
      ..write('%%EOF\n');
    out.add(ascii.encode(infoXrefText.toString()));
    return out.takeBytes();
  }

  static String _num(double value) => value.toStringAsFixed(2);

  /// 把任意文本写成 PDF 十六进制字符串（UTF-16BE + BOM）。
  ///
  /// PDF 的普通字符串只保证 Latin-1，中文元信息（标题 / 作者）必须用
  /// UTF-16BE 的十六进制形式 `<FEFF...>`，这样既保持字节流纯 ASCII，
  /// 又能被阅读器正确显示。
  static String _pdfText(String value) {
    final buffer = StringBuffer('<FEFF');
    for (final unit in value.codeUnits) {
      buffer.write(unit.toRadixString(16).padLeft(4, '0').toUpperCase());
    }
    buffer.write('>');
    return buffer.toString();
  }

  static String _pdfDate(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}${two(time.month)}${two(time.day)}'
        '${two(time.hour)}${two(time.minute)}${two(time.second)}';
  }
}
