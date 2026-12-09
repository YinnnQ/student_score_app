import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:xml/xml.dart';

/// Excel（.xlsx）成绩单读取服务。
///
/// `.xlsx` 的本质是一个 ZIP 包，里面存放若干 XML 文件：
/// - `xl/sharedStrings.xml`：所有文本单元格共用的字符串表；
/// - `xl/worksheets/sheet1.xml`：第一个工作表的行列数据。
///
/// 本服务只做一件事：把第一个工作表读成“行 → 单元格”的二维文本，
/// 再拼成标准 CSV 交给 [CsvImportService] 复用同一套校验与写库逻辑。
/// 这样无论用户交来的是 CSV 还是 Excel，后续流程完全一致。
class XlsxImportService {
  const XlsxImportService._();

  /// 读取 Excel 文件并转换成等价的 CSV 文本。
  ///
  /// 会自动跳过表格上方的标题行，以同时包含「学号」「姓名」的那一行作为表头。
  static Future<String> toCsvText(File file) async {
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
      throw const FormatException('这不是有效的 .xlsx 文件（可能存成了 .xls 旧格式，'
          '请在 Excel 中「另存为 → Excel 工作簿(*.xlsx)」后重试）');
    }

    final entries = _readZip(bytes);
    final sheetName = entries.keys
        .where(
          (name) =>
              name.startsWith('xl/worksheets/') && name.endsWith('.xml'),
        )
        .fold<String?>(
          null,
          (best, name) => best == null || name.compareTo(best) < 0 ? name : best,
        );
    if (sheetName == null) {
      throw const FormatException('Excel 文件里没有工作表');
    }

    final shared = <String>[];
    final sharedXml = entries['xl/sharedStrings.xml'];
    if (sharedXml != null) {
      shared.addAll(_sharedStrings(_decode(sharedXml)));
    }

    final grid = _sheetRows(_decode(entries[sheetName]!), shared);
    final rows = _trimEmptyRows(grid);
    if (rows.isEmpty) {
      throw const FormatException('工作表里没有数据');
    }

    final headerIndex = rows.indexWhere(
      (row) => row.contains('学号') && row.contains('姓名'),
    );
    if (headerIndex < 0) {
      throw const FormatException('没有找到表头行（应包含「学号」「姓名」两列）');
    }

    final buffer = StringBuffer();
    for (final row in rows.skip(headerIndex)) {
      buffer.writeln(row.map(_csvCell).join(','));
    }
    return buffer.toString();
  }

  // ---------------------------------------------------------------------------
  // ZIP 解析（只支持 store / deflate 两种压缩方式，覆盖 Excel 的实际输出）
  // ---------------------------------------------------------------------------

  static Map<String, Uint8List> _readZip(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    // 从文件尾部向前找到中央目录结束标记（End of Central Directory）。
    int eocd = -1;
    final int limit = bytes.length - 22;
    for (int i = limit; i >= 0 && i >= bytes.length - 65557; i--) {
      if (data.getUint32(i, Endian.little) == 0x06054B50) {
        eocd = i;
        break;
      }
    }
    if (eocd < 0) throw const FormatException('ZIP 结构损坏：找不到中央目录');

    final int count = data.getUint16(eocd + 10, Endian.little);
    int offset = data.getUint32(eocd + 16, Endian.little);
    final result = <String, Uint8List>{};

    for (int i = 0; i < count; i++) {
      if (offset + 46 > bytes.length ||
          data.getUint32(offset, Endian.little) != 0x02014B50) {
        break;
      }
      final int method = data.getUint16(offset + 10, Endian.little);
      final int compressedSize = data.getUint32(offset + 20, Endian.little);
      final int nameLength = data.getUint16(offset + 28, Endian.little);
      final int extraLength = data.getUint16(offset + 30, Endian.little);
      final int commentLength = data.getUint16(offset + 32, Endian.little);
      final int localOffset = data.getUint32(offset + 42, Endian.little);
      final String name = utf8.decode(
        bytes.sublist(offset + 46, offset + 46 + nameLength),
        allowMalformed: true,
      );

      final int localNameLength = data.getUint16(localOffset + 26, Endian.little);
      final int localExtraLength =
          data.getUint16(localOffset + 28, Endian.little);
      final int dataStart = localOffset + 30 + localNameLength + localExtraLength;
      final raw = bytes.sublist(dataStart, dataStart + compressedSize);
      result[name] = switch (method) {
        0 => raw,
        8 => Uint8List.fromList(ZLibDecoder(raw: true).convert(raw)),
        _ => Uint8List(0),
      };

      offset += 46 + nameLength + extraLength + commentLength;
    }
    return result;
  }

  static String _decode(Uint8List bytes) {
    // 去掉可能存在的 UTF-8 BOM。
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return utf8.decode(bytes.sublist(3), allowMalformed: true);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  // ---------------------------------------------------------------------------
  // XML 解析
  // ---------------------------------------------------------------------------

  static List<String> _sharedStrings(String xmlText) {
    final document = XmlDocument.parse(xmlText);
    return document
        .findAllElements('si')
        .map((si) => si.findAllElements('t').map((t) => t.innerText).join())
        .toList();
  }

  static List<List<String>> _sheetRows(String xmlText, List<String> shared) {
    final document = XmlDocument.parse(xmlText);
    final rows = <List<String>>[];
    for (final row in document.findAllElements('row')) {
      final cells = <String>[];
      for (final cell in row.findElements('c')) {
        final int index = _columnIndex(cell.getAttribute('r') ?? '');
        while (cells.length < index) {
          cells.add('');
        }
        cells.add(_cellValue(cell, shared));
      }
      rows.add(cells);
    }
    return rows;
  }

  static String _cellValue(XmlElement cell, List<String> shared) {
    final String type = cell.getAttribute('t') ?? 'n';
    if (type == 'inlineStr') {
      return cell
          .findAllElements('t')
          .map((t) => t.innerText)
          .join()
          .trim();
    }
    final value = cell.findElements('v').isEmpty
        ? ''
        : cell.findElements('v').first.innerText.trim();
    if (type == 's') {
      final index = int.tryParse(value);
      if (index == null || index < 0 || index >= shared.length) return '';
      return shared[index].trim();
    }
    if (value.endsWith('.0')) {
      return value.substring(0, value.length - 2);
    }
    return value;
  }

  /// 把 `B12` 这样的单元格引用换算成从 0 开始的列号。
  static int _columnIndex(String reference) {
    int index = 0;
    for (final unit in reference.codeUnits) {
      if (unit < 0x41 || unit > 0x5A) break; // 只处理大写字母
      index = index * 26 + (unit - 0x40);
    }
    return index == 0 ? 0 : index - 1;
  }

  static List<List<String>> _trimEmptyRows(List<List<String>> rows) {
    final cleaned = rows
        .map((row) => row.map((cell) => cell.trim()).toList())
        .where((row) => row.any((cell) => cell.isNotEmpty))
        .toList();
    return cleaned;
  }

  /// 转义成 CSV 单元格：含逗号、引号、换行时用双引号包裹。
  static String _csvCell(String value) {
    if (value.isEmpty) return '';
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
