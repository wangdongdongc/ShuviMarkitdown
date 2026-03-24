import Foundation
import HTMLToMarkdown

/// Converts HTML files (.html, .htm) to Markdown.
public struct HtmlConverter: DocumentConverter {

    public init() {}

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        let ext = options.fileExtension?.lowercased() ?? ""
        guard ext == ".html" || ext == ".htm" else {
            return nil
        }

        let html: String
        switch source {
        case .filePath(let path):
            html = try String(contentsOfFile: path, encoding: .utf8)
        case .data(let data):
            guard let text = String(data: data, encoding: .utf8) else { return nil }
            html = text
        }

        return try convertHtml(html)
    }

    /// Internal conversion from HTML string, used by DocxConverter and XlsxConverter.
    func convertHtml(_ html: String) throws -> ConverterResult {
        let markdown = try HTMLToMarkdown.convert(html, plugins: [
            BasePlugin(),
            CommonmarkPlugin(),
            GFMPlugin(),
        ])

        // Extract title from <title> tag
        let title = extractTitle(from: html)

        return ConverterResult(title: title, markdown: markdown)
    }

    private func extractTitle(from html: String) -> String? {
        guard let range = html.range(of: "<title[^>]*>(.*?)</title>",
                                     options: [.regularExpression, .caseInsensitive]) else {
            return nil
        }
        let match = String(html[range])
        let title = match
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }
}
