import Foundation
import ZIPFoundation

/// Converts ZIP archives to Markdown by recursively extracting and converting each file.
public struct ZipConverter: DocumentConverter {

    public init() {}

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        let ext = options.fileExtension?.lowercased() ?? ""
        guard ext == ".zip" else { return nil }

        let parentConverters = options.parentConverters ?? []
        guard !parentConverters.isEmpty else {
            return ConverterResult(markdown: "[ERROR] No converters available to process zip contents")
        }

        let zipName: String
        if case .filePath(let path) = source {
            zipName = URL(fileURLWithPath: path).lastPathComponent
        } else {
            zipName = "archive.zip"
        }

        let zip = try ZipReader.open(source: source)

        var mdContent = "Content from the zip file `\(zipName)`:\n\n"
        var results: [String] = []

        for entry in zip {
            guard entry.type == .file else { continue }
            let relativePath = entry.path
            let entryExt = "." + (relativePath as NSString).pathExtension.lowercased()

            var data = Data()
            _ = try zip.extract(entry) { data.append($0) }

            let fileOptions = ConverterOptions(
                fileExtension: entryExt,
                parentConverters: parentConverters
            )

            // Try each converter except ZipConverter itself to avoid infinite recursion
            for converter in parentConverters {
                if converter is ZipConverter { continue }
                if let result = try? await converter.convert(source: .data(data), options: fileOptions) {
                    results.append("\n## File: \(relativePath)\n\n\(result.markdown)\n")
                    break
                }
            }
        }

        mdContent += results.joined(separator: "\n")
        return ConverterResult(markdown: mdContent.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
