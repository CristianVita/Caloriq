import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// The few looks a report needs. The order is the order of `cellXfs` below.
enum CellStyle { plain, header, date, number, dayTitle, total, totalNumber, atLeast, totalAtLeast, note }

/// A cell holds a text, a number or nothing.
typedef Cell = ({Object? value, CellStyle style});

typedef Sheet = ({String name, List<double> widths, List<List<Cell>> rows});

/// A minimal .xlsx workbook. The first row of every sheet stays on screen while
/// scrolling, and printing fits the columns on one page width.
Uint8List encodeXlsx(List<Sheet> sheets) {
  final archive = Archive();
  void add(String path, String xml) {
    final bytes = utf8.encode('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>$xml');
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  const package = 'http://schemas.openxmlformats.org/package/2006';
  const office = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const sheetType = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final numbers = [for (var i = 1; i <= sheets.length; i++) i];

  add(
    '[Content_Types].xml',
    '<Types xmlns="$package/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="$sheetType.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="$sheetType.styles+xml"/>'
        '${numbers.map((i) => '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$sheetType.worksheet+xml"/>').join()}'
        '</Types>',
  );
  add(
    '_rels/.rels',
    '<Relationships xmlns="$package/relationships">'
        '<Relationship Id="rId1" Type="$office/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
  );
  add(
    'xl/workbook.xml',
    '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="$office"><sheets>'
        '${numbers.map((i) => '<sheet name="${_escape(sheets[i - 1].name)}" sheetId="$i" r:id="rId$i"/>').join()}'
        '</sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships xmlns="$package/relationships">'
        '${numbers.map((i) => '<Relationship Id="rId$i" Type="$office/worksheet" Target="worksheets/sheet$i.xml"/>').join()}'
        '<Relationship Id="rId${sheets.length + 1}" Type="$office/styles" Target="styles.xml"/>'
        '</Relationships>',
  );
  add('xl/styles.xml', _styles);
  for (final i in numbers) {
    add('xl/worksheets/sheet$i.xml', _sheet(sheets[i - 1]));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

// Number formats: 164 date, 165 whole number, 166 a sum that misses some values.
const _styles =
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<numFmts count="3">'
    '<numFmt numFmtId="164" formatCode="dd\\.mm\\.yyyy"/>'
    '<numFmt numFmtId="165" formatCode="0"/>'
    '<numFmt numFmtId="166" formatCode="&quot;≥ &quot;0"/>'
    '</numFmts>'
    '<fonts count="3">'
    '<font><sz val="11"/><name val="Calibri"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/></font>'
    '<font><i/><sz val="10"/><color rgb="FF666666"/><name val="Calibri"/></font>'
    '</fonts>'
    '<fills count="4">'
    '<fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFC8E6C9"/></patternFill></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFEEF5EE"/></patternFill></fill>'
    '</fills>'
    '<borders count="1"><border/></borders>'
    '<cellStyleXfs count="1"><xf/></cellStyleXfs>'
    '<cellXfs count="10">'
    '<xf applyAlignment="1"><alignment wrapText="1" vertical="top"/></xf>'
    '<xf fontId="1" fillId="2" applyFont="1" applyFill="1" applyAlignment="1"><alignment wrapText="1" vertical="center"/></xf>'
    '<xf numFmtId="164" applyNumberFormat="1" applyAlignment="1"><alignment horizontal="left"/></xf>'
    '<xf numFmtId="165" applyNumberFormat="1"/>'
    '<xf fontId="1" fillId="2" applyFont="1" applyFill="1"/>'
    '<xf fontId="1" fillId="3" applyFont="1" applyFill="1"/>'
    '<xf numFmtId="165" fontId="1" fillId="3" applyNumberFormat="1" applyFont="1" applyFill="1"/>'
    '<xf numFmtId="166" applyNumberFormat="1"/>'
    '<xf numFmtId="166" fontId="1" fillId="3" applyNumberFormat="1" applyFont="1" applyFill="1"/>'
    '<xf fontId="2" applyFont="1"/>'
    '</cellXfs>'
    '</styleSheet>';

String _sheet(Sheet sheet) {
  final xml = StringBuffer(
    '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>'
    '<sheetViews><sheetView workbookViewId="0">'
    '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
    '</sheetView></sheetViews><cols>',
  );
  for (final (i, width) in sheet.widths.indexed) {
    xml.write('<col min="${i + 1}" max="${i + 1}" width="$width" customWidth="1"/>');
  }
  xml.write('</cols><sheetData>');
  for (final (r, row) in sheet.rows.indexed) {
    xml.write('<row r="${r + 1}">');
    for (final (c, cell) in row.indexed) {
      final ref = '${String.fromCharCode(65 + c)}${r + 1}';
      final style = cell.style.index;
      xml.write(switch (cell.value) {
        null => '<c r="$ref" s="$style"/>',
        final num n => '<c r="$ref" s="$style"><v>$n</v></c>',
        final value =>
          '<c r="$ref" s="$style" t="inlineStr"><is><t xml:space="preserve">${_escape('$value')}</t></is></c>',
      });
    }
    xml.write('</row>');
  }
  xml.write(
    '</sheetData>'
    '<pageMargins left="0.4" right="0.4" top="0.5" bottom="0.5" header="0.3" footer="0.3"/>'
    '<pageSetup paperSize="9" orientation="landscape" fitToHeight="0"/>'
    '</worksheet>',
  );
  return xml.toString();
}

/// Food names come from the user and the internet: escape them, and drop the
/// control characters XML does not allow.
String _escape(String text) => text
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\uFFFE\uFFFF]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
