import Foundation

/// Converts Jupyter Notebook (.ipynb) files to Markdown.
public struct IpynbConverter: DocumentConverter {

    public init() {}

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        let ext = options.fileExtension?.lowercased() ?? ""
        guard ext == ".ipynb" else { return nil }

        let data: Data
        switch source {
        case .filePath(let path):
            data = try Data(contentsOf: URL(fileURLWithPath: path))
        case .data(let d):
            data = d
        }

        guard let notebook = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw MarkItDownError.conversionFailed("Failed to parse .ipynb JSON")
        }

        return convertNotebook(notebook)
    }

    private func convertNotebook(_ notebook: [String: Any]) -> ConverterResult {
        let cells = notebook["cells"] as? [[String: Any]] ?? []
        var mdOutput: [String] = []
        var title: String? = nil

        for cell in cells {
            let cellType = cell["cell_type"] as? String ?? ""
            let sourceLines = cell["source"] as? [String] ?? []
            let sourceText = sourceLines.joined()

            switch cellType {
            case "markdown":
                mdOutput.append(sourceText)
                // Extract first H1 as title
                if title == nil {
                    for line in sourceLines {
                        if line.hasPrefix("# ") {
                            title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
                            break
                        }
                    }
                }

            case "code":
                // Detect kernel language
                let lang = (notebook["metadata"] as? [String: Any])
                    .flatMap { $0["kernelspec"] as? [String: Any] }
                    .flatMap { $0["language"] as? String }
                    ?? "python"
                mdOutput.append("```\(lang)\n\(sourceText)\n```")

            case "raw":
                mdOutput.append("```\n\(sourceText)\n```")

            default:
                break
            }
        }

        // Fallback title from metadata
        if title == nil {
            title = (notebook["metadata"] as? [String: Any])?["title"] as? String
        }

        return ConverterResult(title: title, markdown: mdOutput.joined(separator: "\n\n"))
    }
}
