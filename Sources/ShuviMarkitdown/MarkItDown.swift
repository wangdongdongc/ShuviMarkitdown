import Foundation

/// Error types for MarkItDown.
public enum MarkItDownError: Error, LocalizedError {
    case conversionFailed(String)
    case unsupportedFormat(String)
    case fileNotFound(String)

    public var errorDescription: String? {
        switch self {
        case .conversionFailed(let msg): return "Conversion failed: \(msg)"
        case .unsupportedFormat(let msg): return "Unsupported format: \(msg)"
        case .fileNotFound(let msg): return "File not found: \(msg)"
        }
    }
}

/// Main entry point for converting files, URLs, and data to Markdown.
///
/// Usage:
/// ```swift
/// let mid = MarkItDown()
/// let result = try await mid.convert("/path/to/file.pdf")
/// print(result.markdown)
/// ```
public final class MarkItDown: Sendable {

    private let converters: [any DocumentConverter]

    public init() {
        // Order matters: last registered has highest priority (tried first).
        // We build in reverse priority order, then reverse.
        var list: [any DocumentConverter] = [
            PlainTextConverter(),
            HtmlConverter(),
            DocxConverter(),
            XlsxConverter(),
            ImageConverter(),
            IpynbConverter(),
            PdfConverter(),
            ZipConverter(),
            UrlConverter(),
        ]
        list.reverse()
        self.converters = list
    }

    /// Convert a file path or URL string to Markdown.
    public func convert(_ source: String, options: ConverterOptions = ConverterOptions()) async throws -> ConverterResult {
        if source.hasPrefix("http://") || source.hasPrefix("https://") {
            return try await convertUrl(source, options: options)
        } else {
            return try await convertLocal(source, options: options)
        }
    }

    /// Convert in-memory data to Markdown.
    /// `fileExtension` is required (e.g. ".pdf", ".docx").
    public func convertData(_ data: Data, fileExtension: String, options: ConverterOptions = ConverterOptions()) async throws -> ConverterResult {
        var opts = options
        opts.fileExtension = fileExtension
        return try await runConverters(source: .data(data), extensions: [fileExtension], options: opts)
    }

    // MARK: - Private

    private func convertUrl(_ urlString: String, options: ConverterOptions) async throws -> ConverterResult {
        var opts = options
        opts.url = urlString

        // Determine extension from URL path
        let extensions = extensionsFromUrl(urlString, override: options.fileExtension)

        // For URLs, we use UrlConverter which fetches and converts
        return try await runConverters(source: .data(Data()), extensions: extensions, options: opts)
    }

    private func convertLocal(_ path: String, options: ConverterOptions) async throws -> ConverterResult {
        let fm = FileManager.default
        guard fm.fileExists(atPath: path) else {
            throw MarkItDownError.fileNotFound(path)
        }

        let ext = options.fileExtension ?? {
            let e = (path as NSString).pathExtension
            return e.isEmpty ? "" : ".\(e)"
        }()

        var opts = options
        opts.fileExtension = ext.lowercased()

        return try await runConverters(source: .filePath(path), extensions: [ext.lowercased()], options: opts)
    }

    private func runConverters(
        source: ConvertSource,
        extensions: [String],
        options: ConverterOptions
    ) async throws -> ConverterResult {
        var opts = options
        opts.parentConverters = converters

        var lastError: Error?

        for ext in extensions {
            var extOpts = opts
            extOpts.fileExtension = ext

            for converter in converters {
                do {
                    if let result = try await converter.convert(source: source, options: extOpts) {
                        var normalized = result
                        // Normalize output
                        normalized.markdown = normalized.markdown
                            .replacingOccurrences(of: "\r\n", with: "\n")
                            .replacingOccurrences(of: "\r", with: "\n")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        // Collapse excessive newlines
                        while normalized.markdown.contains("\n\n\n") {
                            normalized.markdown = normalized.markdown
                                .replacingOccurrences(of: "\n\n\n", with: "\n\n")
                        }
                        return normalized
                    }
                } catch {
                    lastError = error
                }
            }
        }

        if let error = lastError {
            throw error
        }

        throw MarkItDownError.unsupportedFormat(
            "Could not convert to markdown. Extensions tried: \(extensions.joined(separator: ", "))"
        )
    }

    private func extensionsFromUrl(_ urlString: String, override: String?) -> [String] {
        var exts: [String] = []
        if let ext = override {
            exts.append(ext)
        }
        if let url = URL(string: urlString) {
            let pathExt = url.pathExtension
            if !pathExt.isEmpty {
                exts.append(".\(pathExt.lowercased())")
            }
        }
        // Default to HTML for URLs
        if exts.isEmpty {
            exts.append(".html")
        }
        return exts
    }
}
