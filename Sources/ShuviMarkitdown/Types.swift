import Foundation

/// Result of a document conversion.
public struct ConverterResult: Sendable {
    public var title: String?
    public var markdown: String

    public init(title: String? = nil, markdown: String) {
        self.title = title
        self.markdown = markdown
    }
}

/// Options passed to converters.
public struct ConverterOptions: Sendable {
    public var fileExtension: String?
    public var url: String?
    /// Internal: parent converters for recursive conversion (e.g. ZIP).
    public var parentConverters: [any DocumentConverter]?

    public init(
        fileExtension: String? = nil,
        url: String? = nil,
        parentConverters: [any DocumentConverter]? = nil
    ) {
        self.fileExtension = fileExtension
        self.url = url
        self.parentConverters = parentConverters
    }
}

/// Source material for conversion.
public enum ConvertSource: Sendable {
    case filePath(String)
    case data(Data)
}

/// Protocol all converters implement.
public protocol DocumentConverter: Sendable {
    func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult?
}
