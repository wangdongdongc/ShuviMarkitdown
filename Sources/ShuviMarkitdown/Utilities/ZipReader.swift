import Foundation
import ZIPFoundation

/// Helper to open ZIP archives from file path or data, using the non-deprecated throwing initializer.
enum ZipReader {
    static func open(source: ConvertSource) throws -> Archive {
        switch source {
        case .filePath(let path):
            return try Archive(url: URL(fileURLWithPath: path), accessMode: .read)
        case .data(let data):
            return try Archive(data: data, accessMode: .read)
        }
    }
}
