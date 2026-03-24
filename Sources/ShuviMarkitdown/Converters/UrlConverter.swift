import Foundation

/// Fetches a URL and converts the HTML content to Markdown.
public struct UrlConverter: DocumentConverter {

    public init() {}

    private static let timeoutSeconds: TimeInterval = 30
    private static let maxResponseBytes = 5 * 1024 * 1024  // 5MB
    private static let userAgent = "Mozilla/5.0 (compatible; ShuviMarkitdown/1.0)"

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        // This converter only handles URL sources routed by MarkItDown
        guard let urlString = options.url else { return nil }
        let ext = options.fileExtension?.lowercased() ?? ""
        guard ext == ".html" || ext == ".htm" || ext.isEmpty else { return nil }

        guard let url = URL(string: urlString) else {
            throw MarkItDownError.conversionFailed("Invalid URL: \(urlString)")
        }

        var request = URLRequest(url: url, timeoutInterval: Self.timeoutSeconds)
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)

        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode >= 400 {
            throw MarkItDownError.conversionFailed("HTTP \(httpResponse.statusCode) for URL: \(urlString)")
        }

        guard data.count <= Self.maxResponseBytes else {
            throw MarkItDownError.conversionFailed("Response too large (\(data.count) bytes)")
        }

        guard let html = String(data: data, encoding: .utf8) else {
            throw MarkItDownError.conversionFailed("Failed to decode response as UTF-8")
        }

        let htmlConverter = HtmlConverter()
        var result = try htmlConverter.convertHtml(html)

        // Prepend URL info
        let titlePart = result.title.map { " — \($0)" } ?? ""
        result.markdown = "URL: \(urlString)\(titlePart)\n\n\(result.markdown)"

        return result
    }
}
