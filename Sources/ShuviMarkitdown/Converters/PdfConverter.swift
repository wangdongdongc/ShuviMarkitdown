import Foundation
import PDFKit

/// Converts PDF files to Markdown using macOS native PDFKit.
public struct PdfConverter: DocumentConverter {

    public init() {}

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        let ext = options.fileExtension?.lowercased() ?? ""
        guard ext == ".pdf" else { return nil }

        let pdfDocument: PDFDocument?
        switch source {
        case .filePath(let path):
            pdfDocument = PDFDocument(url: URL(fileURLWithPath: path))
        case .data(let data):
            pdfDocument = PDFDocument(data: data)
        }

        guard let pdf = pdfDocument else {
            throw MarkItDownError.conversionFailed("Failed to open PDF document")
        }

        var pages: [String] = []
        for i in 0..<pdf.pageCount {
            guard let page = pdf.page(at: i) else { continue }
            if let text = page.string, !text.isEmpty {
                pages.append(text)
            }
        }

        let markdown = pages.joined(separator: "\n\n---\n\n")
        return ConverterResult(
            title: pdf.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String,
            markdown: markdown
        )
    }
}
