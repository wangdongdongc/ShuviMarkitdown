import Foundation

/// Converts plain text files (.txt, .csv, .tsv, .md, .json, .xml, .yaml, .yml, .log, .ini, .cfg, .conf, .sh, .bash, .zsh, etc.)
public struct PlainTextConverter: DocumentConverter {

    public init() {}

    private static let textExtensions: Set<String> = [
        ".txt", ".csv", ".tsv", ".md", ".markdown",
        ".json", ".xml", ".yaml", ".yml",
        ".log", ".ini", ".cfg", ".conf",
        ".sh", ".bash", ".zsh", ".fish",
        ".py", ".js", ".ts", ".jsx", ".tsx",
        ".swift", ".go", ".rs", ".rb", ".java", ".kt", ".c", ".cpp", ".h", ".hpp",
        ".css", ".scss", ".less", ".sass",
        ".sql", ".graphql",
        ".toml", ".env", ".gitignore", ".editorconfig",
        ".makefile", ".dockerfile",
    ]

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        let ext = options.fileExtension?.lowercased() ?? ""

        // Check known text extensions
        guard Self.textExtensions.contains(ext) || ext.isEmpty else {
            return nil
        }

        let content: String
        switch source {
        case .filePath(let path):
            content = try String(contentsOfFile: path, encoding: .utf8)
        case .data(let data):
            guard let text = String(data: data, encoding: .utf8) else {
                return nil
            }
            content = text
        }

        return ConverterResult(markdown: content)
    }
}
