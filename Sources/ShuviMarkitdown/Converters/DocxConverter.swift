import Foundation
import ZIPFoundation

/// Converts DOCX files to Markdown.
/// DOCX is a ZIP archive containing XML files. We parse word/document.xml and convert to HTML, then to Markdown.
public struct DocxConverter: DocumentConverter {

    public init() {}

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        let ext = options.fileExtension?.lowercased() ?? ""
        guard ext == ".docx" else { return nil }

        let zip = try ZipReader.open(source: source)

        // Extract word/document.xml
        guard let documentEntry = zip["word/document.xml"] else {
            throw MarkItDownError.conversionFailed("DOCX missing word/document.xml")
        }

        var documentData = Data()
        _ = try zip.extract(documentEntry) { data in
            documentData.append(data)
        }

        // Extract relationships for hyperlinks
        let relationships = extractRelationships(from: zip)

        // Extract styles for list detection
        let numberingMap = extractNumbering(from: zip)

        // Parse document XML
        let xml = try XMLDocument(data: documentData, options: [.nodePreserveWhitespace])
        guard let root = xml.rootElement() else {
            throw MarkItDownError.conversionFailed("Invalid document.xml")
        }

        // Convert OOXML to HTML
        let html = convertDocumentToHtml(root, relationships: relationships, numberingMap: numberingMap)

        // HTML to Markdown
        let htmlConverter = HtmlConverter()
        let result = try htmlConverter.convertHtml(html)

        // Extract title from core.xml properties
        let title = extractTitle(from: zip)

        return ConverterResult(title: title ?? result.title, markdown: result.markdown)
    }

    // MARK: - OOXML to HTML

    private func convertDocumentToHtml(
        _ root: XMLElement,
        relationships: [String: String],
        numberingMap: [String: String]
    ) -> String {
        var html = ""
        let body = findElement(root, localName: "body")
        guard let body = body else { return "" }

        for child in body.children ?? [] {
            guard let element = child as? XMLElement else { continue }
            let localName = element.localName ?? element.name ?? ""

            switch localName {
            case "p":
                html += convertParagraph(element, relationships: relationships, numberingMap: numberingMap)
            case "tbl":
                html += convertTable(element, relationships: relationships)
            default:
                break
            }
        }

        return html
    }

    private func convertParagraph(
        _ para: XMLElement,
        relationships: [String: String],
        numberingMap: [String: String]
    ) -> String {
        // Check paragraph properties for heading style
        let pPr = findElement(para, localName: "pPr")
        let pStyle = findElement(pPr, localName: "pStyle")
        let styleVal = pStyle?.attribute(forLocalName: "val", uri: nil)?.stringValue
            ?? pStyle?.attribute(forName: "w:val")?.stringValue
            ?? ""

        // Check for list (numPr)
        let numPr = findElement(pPr, localName: "numPr")
        let isListItem = numPr != nil

        // Collect runs
        var text = ""
        for child in para.children ?? [] {
            guard let run = child as? XMLElement else { continue }
            let ln = run.localName ?? run.name ?? ""

            if ln == "r" {
                text += convertRun(run, relationships: relationships)
            } else if ln == "hyperlink" {
                let rId = run.attribute(forLocalName: "id", uri: "http://schemas.openxmlformats.org/officeDocument/2006/relationships")?.stringValue
                    ?? run.attribute(forName: "r:id")?.stringValue
                let href = rId.flatMap { relationships[$0] }
                var linkText = ""
                for subchild in run.children ?? [] {
                    guard let subRun = subchild as? XMLElement,
                          (subRun.localName ?? subRun.name ?? "") == "r" else { continue }
                    linkText += convertRun(subRun, relationships: relationships)
                }
                if let href = href, !linkText.isEmpty {
                    text += "<a href=\"\(escapeHtml(href))\">\(linkText)</a>"
                } else {
                    text += linkText
                }
            }
        }

        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ""
        }

        // Determine heading level
        if let level = headingLevel(from: styleVal) {
            return "<h\(level)>\(text)</h\(level)>"
        }

        if isListItem {
            return "<li>\(text)</li>"
        }

        return "<p>\(text)</p>"
    }

    private func convertRun(_ run: XMLElement, relationships: [String: String]) -> String {
        var text = ""

        // Check run properties for bold/italic
        let rPr = findElement(run, localName: "rPr")
        let isBold = findElement(rPr, localName: "b") != nil
        let isItalic = findElement(rPr, localName: "i") != nil

        for child in run.children ?? [] {
            guard let el = child as? XMLElement else { continue }
            let ln = el.localName ?? el.name ?? ""

            switch ln {
            case "t":
                text += el.stringValue ?? ""
            case "tab":
                text += "\t"
            case "br":
                text += "<br>"
            case "drawing", "pict":
                // Skip images for now
                break
            default:
                break
            }
        }

        if isBold { text = "<strong>\(text)</strong>" }
        if isItalic { text = "<em>\(text)</em>" }

        return text
    }

    private func convertTable(_ table: XMLElement, relationships: [String: String]) -> String {
        var html = "<table>"
        for child in table.children ?? [] {
            guard let row = child as? XMLElement,
                  (row.localName ?? row.name ?? "") == "tr" else { continue }
            html += "<tr>"
            for cellNode in row.children ?? [] {
                guard let cell = cellNode as? XMLElement,
                      (cell.localName ?? cell.name ?? "") == "tc" else { continue }
                var cellText = ""
                for para in cell.children ?? [] {
                    guard let p = para as? XMLElement,
                          (p.localName ?? p.name ?? "") == "p" else { continue }
                    let pHtml = convertParagraph(p, relationships: relationships, numberingMap: [:])
                    // Strip <p> tags for table cells
                    let stripped = pHtml
                        .replacingOccurrences(of: "<p>", with: "")
                        .replacingOccurrences(of: "</p>", with: " ")
                    cellText += stripped
                }
                html += "<td>\(cellText.trimmingCharacters(in: .whitespaces))</td>"
            }
            html += "</tr>"
        }
        html += "</table>"
        return html
    }

    // MARK: - Relationships

    private func extractRelationships(from zip: Archive) -> [String: String] {
        guard let entry = zip["word/_rels/document.xml.rels"] else { return [:] }
        var data = Data()
        _ = try? zip.extract(entry) { data.append($0) }

        guard let xml = try? XMLDocument(data: data, options: []),
              let root = xml.rootElement() else { return [:] }

        var rels: [String: String] = [:]
        for child in root.children ?? [] {
            guard let el = child as? XMLElement else { continue }
            let id = el.attribute(forName: "Id")?.stringValue ?? ""
            let target = el.attribute(forName: "Target")?.stringValue ?? ""
            let type = el.attribute(forName: "Type")?.stringValue ?? ""
            if type.contains("hyperlink") {
                rels[id] = target
            }
        }
        return rels
    }

    private func extractNumbering(from zip: Archive) -> [String: String] {
        // Simplified: we don't parse full numbering, just detect list items via numPr
        return [:]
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
                let title = el.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
                return title?.isEmpty == true ? nil : title
            }
        }
        return nil
    }

    // MARK: - Helpers

    private func headingLevel(from style: String) -> Int? {
        let s = style.lowercased()
        // Heading1, Heading2, ... or heading 1, etc.
        if s.hasPrefix("heading") {
            let num = s.replacingOccurrences(of: "heading", with: "")
                .trimmingCharacters(in: .whitespaces)
            return Int(num)
        }
        // Title = h1
        if s == "title" { return 1 }
        if s == "subtitle" { return 2 }
        return nil
    }

    private func findElement(_ element: XMLElement?, localName: String) -> XMLElement? {
        guard let element = element else { return nil }
        for child in element.children ?? [] {
            guard let el = child as? XMLElement else { continue }
            if (el.localName ?? el.name ?? "").lowercased() == localName.lowercased() {
                return el
            }
        }
        return nil
    }

    private func escapeHtml(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}
