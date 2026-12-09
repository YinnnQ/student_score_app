import 'dart:convert';
import 'dart:typed_data';

/// 极简 XLSX 写入器：手工拼装 OOXML 并用 ZIP（store 模式）打包。
///
/// 之所以自己写而不引入第三方库，是因为本项目只需要"把二维表格写成
/// 一个 Excel 能打开、列宽合适、学号不被当成科学计数法"的文件：
/// - ZIP 用 store（不压缩），省去 deflate 依赖，文件略大但完全合法；
/// - 文本单元格用 inlineStr，数字单元格用 <v>，Excel 会分别按文本/数字显示；
/// - 通过 <cols> 指定列宽，避免双击打开后学号、班级被相邻单元格挡住。
class XlsxWriter {
  const XlsxWriter._();

  /// 生成 xlsx 字节流。
  ///
  /// [rows] 为二维表格，第一行视为表头（会冻结）；
  /// [columnWidths] 与列一一对应，单位是 Excel 的字符宽度。
  static Uint8List build({
    required List<List<String>> rows,
    required List<double> columnWidths,
    String sheetName = 'Sheet1',
  }) {
    final files = <String, List<int>>{};

    files['[Content_Types].xml'] = utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>',
    );

    files['_rels/.rels'] = utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>',
    );

    files['xl/workbook.xml'] = utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="${_xml(sheetName)}" sheetId="1" r:id="rId1"/></sheets>'
      '</workbook>',
    );

    files['xl/_rels/workbook.xml.rels'] = utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>',
    );

    files['xl/styles.xml'] = utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="1"><font><sz val="11"/><name val="等线"/></font></fonts>'
      '<fills count="2"><fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill></fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>',
    );

    files['xl/worksheets/sheet1.xml'] = utf8.encode(_sheetXml(rows, columnWidths));

    return _zip(files);
  }

  // ---------------------------------------------------------------------------
  // 工作表 XML
  // ---------------------------------------------------------------------------

  static String _sheetXml(List<List<String>> rows, List<double> widths) {
    final buffer = StringBuffer()
      ..write(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
      );

    // 冻结首行（表头）
    buffer.write(
      '<sheetViews><sheetView workbookViewId="0">'
      '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
      '</sheetView></sheetViews>',
    );

    if (widths.isNotEmpty) {
      buffer.write('<cols>');
      for (var i = 0; i < widths.length; i++) {
        buffer.write(
          '<col min="${i + 1}" max="${i + 1}" '
          'width="${widths[i].toStringAsFixed(2)}" customWidth="1"/>',
        );
      }
      buffer.write('</cols>');
    }

    buffer.write('<sheetData>');
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      buffer.write('<row r="${r + 1}">');
      for (var c = 0; c < row.length; c++) {
        final value = row[c];
        if (value.isEmpty) continue;
        final ref = '${_columnLetter(c)}${r + 1}';
        if (_isNumber(value) && !_looksLikeId(value)) {
          buffer.write('<c r="$ref"><v>$value</v></c>');
        } else {
          buffer.write(
            '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">'
            '${_xml(value)}</t></is></c>',
          );
        }
      }
      buffer.write('</row>');
    }
    buffer.write('</sheetData></worksheet>');
    return buffer.toString();
  }

  static bool _isNumber(String value) =>
      RegExp(r'^-?\d+(\.\d+)?$').hasMatch(value);

  /// 学号这类长整数按文本写入：既保留前导 0，也避免 Excel 显示成科学计数法。
  static bool _looksLikeId(String value) =>
      RegExp(r'^\d{10,}$').hasMatch(value);

  static String _columnLetter(int index) {
    var value = index + 1;
    final letters = StringBuffer();
    while (value > 0) {
      final rem = (value - 1) % 26;
      letters.write(String.fromCharCode(65 + rem));
      value = (value - 1) ~/ 26;
    }
    return letters.toString().split('').reversed.join();
  }

  static String _xml(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  // ---------------------------------------------------------------------------
  // ZIP（store 模式）
  // ---------------------------------------------------------------------------

  static Uint8List _zip(Map<String, List<int>> files) {
    final out = BytesBuilder();
    final central = BytesBuilder();
    var offset = 0;

    files.forEach((name, bytes) {
      final nameBytes = utf8.encode(name);
      final crc = _crc32(bytes);

      // 本地文件头
      final header = ByteData(30);
      header.setUint32(0, 0x04034B50, Endian.little);
      header.setUint16(4, 20, Endian.little); // version needed
      header.setUint16(6, 0x0800, Endian.little); // UTF-8 名称
      header.setUint16(8, 0, Endian.little); // store
      header.setUint16(10, 0, Endian.little); // time
      header.setUint16(12, 0x21, Endian.little); // date（1996 起的固定值即可）
      header.setUint32(14, crc, Endian.little);
      header.setUint32(18, bytes.length, Endian.little);
      header.setUint32(22, bytes.length, Endian.little);
      header.setUint16(26, nameBytes.length, Endian.little);
      header.setUint16(28, 0, Endian.little);

      out.add(header.buffer.asUint8List());
      out.add(nameBytes);
      out.add(bytes);

      // 中央目录项
      final entry = ByteData(46);
      entry.setUint32(0, 0x02014B50, Endian.little);
      entry.setUint16(4, 20, Endian.little);
      entry.setUint16(6, 20, Endian.little);
      entry.setUint16(8, 0x0800, Endian.little);
      entry.setUint16(10, 0, Endian.little);
      entry.setUint16(12, 0, Endian.little);
      entry.setUint16(14, 0x21, Endian.little);
      entry.setUint32(16, crc, Endian.little);
      entry.setUint32(20, bytes.length, Endian.little);
      entry.setUint32(24, bytes.length, Endian.little);
      entry.setUint16(28, nameBytes.length, Endian.little);
      entry.setUint16(30, 0, Endian.little);
      entry.setUint16(32, 0, Endian.little);
      entry.setUint16(34, 0, Endian.little);
      entry.setUint16(36, 0, Endian.little);
      entry.setUint32(38, 0, Endian.little);
      entry.setUint32(42, offset, Endian.little);

      central.add(entry.buffer.asUint8List());
      central.add(nameBytes);

      offset += 30 + nameBytes.length + bytes.length;
    });

    final centralBytes = central.toBytes();
    out.add(centralBytes);

    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054B50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, files.length, Endian.little);
    eocd.setUint16(10, files.length, Endian.little);
    eocd.setUint32(12, centralBytes.length, Endian.little);
    eocd.setUint32(16, offset, Endian.little);
    eocd.setUint16(20, 0, Endian.little);
    out.add(eocd.buffer.asUint8List());

    return out.toBytes();
  }

  static final List<int> _crcTable = List<int>.generate(256, (index) {
    var c = index;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    return c;
  });

  static int _crc32(List<int> bytes) {
    var crc = 0xFFFFFFFF;
    for (final byte in bytes) {
      crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
