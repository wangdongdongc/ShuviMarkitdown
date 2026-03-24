import Foundation
import ZIPFoundation

/// Converts XLSX files to Markdown tables.
/// XLSX is a ZIP archive containing XML files. We parse shared strings and worksheet sheets.
public struct XlsxConverter: DocumentConverter {

    public init() {}

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        let ext = options.fileExtension?.lowercased() ?? ""
        guard ext == ".xlsx" else { return nil }

        let zip = try ZipReader.open(source: source)

        // Load shared strings
        let sharedStrings = loadSharedStrings(from: zip)

        // Load workbook to get sheet names and order
        let sheetInfos = loadSheetInfos(from: zip)

        var mdContent = ""
        for info in sheetInfos {
            guard let entry = zip["xl/worksheets/\(info.file)"] else { continue }
            var data = Data()
            _ = try zip.extract(entry) { data.append($0) }

            let rows = parseSheet(data: data, sharedStrings: sharedStrings)
            guard !rows.isEmpty else { continue }

            mdContent += "## \(info.name)\n\n"
            mdContent += rowsToMarkdownTable(rows)
            mdContent += "\n\n"
        }

        // Extract title from docProps
        let title = extractTitle(from: zip)

        return ConverterResult(title: title, markdown: mdContent.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    // MARK: - Shared Strings

    private func loadSharedStrings(from zip: Archive) -> [String] {
        guard let entry = zip["xl/sharedStrings.xml"] else { return [] }
        var data = Data()
        _ = try? zip.extract(entry) { data.append($0) }

        guard let xml = try? XMLDocument(data: data, options: []),
              let root = xml.rootElement() else { return [] }

        var strings: [String] = []
        for child in root.children ?? [] {
            guard let si = child as? XMLElement,
                  (si.localName ?? si.name ?? "") == "si" else { continue }
            // Collect all <t> text within this <si>
            strings.append(collectText(si))
        }
        return strings
    }

    private func collectText(_ element: XMLElement) -> String {
        var text = ""
        for child in element.children ?? [] {
            if let el = child as? XMLElement {
                let ln = el.localName ?? el.name ?? ""
                if ln == "t" {
                    text += el.stringValue ?? ""
                } else {
                    text += collectText(el)
                }
            }
        }
        return text
    }

    // MARK: - Sheet Info

    private struct SheetInfo {
        let name: String
        let file: String  // e.g. "sheet1.xml"
    }

    private func loadSheetInfos(from zip: Archive) -> [SheetInfo] {
        guard let entry = zip["xl/workbook.xml"] else { return [] }
        var data = Data()
        _ = try? zip.extract(entry) { data.append($0) }

        guard let xml = try? XMLDocument(data: data, options: []),
              let root = xml.rootElement() else { return [] }

        var infos: [SheetInfo] = []
        let sheets = findElements(root, localName: "sheet")
        for (i, sheet) in sheets.enumerated() {
            let name = sheet.attribute(forName: "name")?.stringValue ?? "Sheet\(i + 1)"
            let file = "sheet\(i + 1).xml"
            infos.append(SheetInfo(name: name, file: file))
        }
        return infos
    }

    // MARK: - Sheet Parsing

    private func parseSheet(data: Data, sharedStrings: [String]) -> [[String]] {
        guard let xml = try? XMLDocument(data: data, options: []),
              let root = xml.rootElement() else { return [] }

        let rowElements = findElements(root, localName: "row")
        var rows: [[String]] = []
        var maxCol = 0

        for row in rowElements {
            let cells = findElements(row, localName: "c")
            var rowData: [(col: Int, value: String)] = []

            for cell in cells {
                let ref = cell.attribute(forName: "r")?.stringValue ?? ""
                let colIndex = columnIndex(from: ref)
                let type = cell.attribute(forName: "t")?.stringValue
                let vElement = findElements(cell, localName: "v").first
                let rawValue = vElement?.stringValue ?? ""

                let value: String
                if type == "s", let idx = Int(rawValue), idx < sharedStrings.count {
                    // Shared string reference
                    value = sharedStrings[idx]
                } else if type == "inlineStr" {
                    // Inline string: collect <is><t> text
                    let is_ = findElements(cell, localName: "is").first
                    value = is_.map { collectText($0) } ?? rawValue
                } else {
                    value = rawValue
                }

                rowData.append((col: colIndex, value: value))
                maxCol = max(maxCol, colIndex)
            }

            // Build sparse row
            var fullRow = Array(repeating: "", count: maxCol + 1)
            for (col, value) in rowData {
                if col < fullRow.count {
                    fullRow[col] = value
                }
            }
            rows.append(fullRow)
        }

        // Normalize column count
        guard !rows.isEmpty else { return [] }
        let colCount = rows.map(\.count).max() ?? 0
        return rows.map { row in
            row + Array(repeating: "", count: max(0, colCount - row.count))
        }
    }

    /// Convert Excel column reference (e.g. "A", "B", "AA") to 0-based index.
    private func columnIndex(from cellRef: String) -> Int {
        var col = 0
        for ch in cellRef {
            guard ch.isLetter else { break }
            col = col * 26 + Int(ch.asciiValue! - Character("A").asciiValue!) + 1
        }
        return max(0, col - 1)
    }

    // MARK: - Markdown Table

    private func rowsToMarkdownTable(_ rows: [[String]]) -> String {
        guard let first = rows.first else { return "" }
        let colCount = first.count

        var lines: [String] = []

        // Header
        let header = "| " + first.map { escape($0) }.joined(separator: " | ") + " |"
        lines.append(header)

        // Separator
        let sep = "| " + Array(repeating: "---", count: colCount).joined(separator: " | ") + " |"
        lines.append(sep)

        // Data
        for row in rows.dropFirst() {
            let line = "| " + row.map { escape($0) }.joined(separator: " | ") + " |"
            lines.append(line)
        }

        return lines.joined(separator: "\n")
    }

    private func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\n", with: " ")
    }

    // MARK: - Helpers

    private func findElements(_ node: XMLNode, localName: String) -> [XMLElement] {
        var results: [XMLElement] = []
        for child in node.children ?? [] {
            guard let el = child as? XMLElement else { continue }
            if (el.localName ?? el.name ?? "").lowercased() == localName.lowercased() {
                results.append(el)
            }
            results.append(contentsOf: findElements(el, localName: localName))
        }
        return results
    }

    private func extractTitle(from zip: Archive) -> String? {
        guard let entry = zip["docProps/core.xml"] else { return nil }
        var data = Data()
        _ = try? zip.extract(entry) { data.append($0) }
        guard let xml = try? XMLDocument(data: data, options: []),
              let root = xml.rootElement() else { return nil }

        for child in root.children ?? [] {
            guard let el = child as? XMLElement else { continue }
            if (el.localName ?? el.name ?? "").lowercased() == "title" {
                let t = el.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
                return t?.isEmpty == true ? nil : t
            }
        }
        return nil
    }
}
