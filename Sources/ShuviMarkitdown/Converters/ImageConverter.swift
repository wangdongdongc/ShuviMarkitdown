import Foundation
import ImageIO

/// Converts image files (.jpg, .jpeg, .png, .gif, .bmp, .tiff, .heic, .webp) to Markdown with EXIF metadata.
public struct ImageConverter: DocumentConverter {

    public init() {}

    private static let supportedExtensions: Set<String> = [
        ".jpg", ".jpeg", ".png", ".gif", ".bmp", ".tiff", ".heic", ".webp",
    ]

    public func convert(source: ConvertSource, options: ConverterOptions) async throws -> ConverterResult? {
        let ext = options.fileExtension?.lowercased() ?? ""
        guard Self.supportedExtensions.contains(ext) else { return nil }

        let imageSource: CGImageSource?
        switch source {
        case .filePath(let path):
            imageSource = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)
        case .data(let data):
            imageSource = CGImageSourceCreateWithData(data as CFData, nil)
        }

        guard let src = imageSource else {
            throw MarkItDownError.conversionFailed("Failed to open image")
        }

        var mdContent = ""

        // Extract metadata from first image
        if let properties = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any] {
            // Image dimensions
            if let width = properties[kCGImagePropertyPixelWidth as String],
               let height = properties[kCGImagePropertyPixelHeight as String] {
                mdContent += "ImageSize: \(width)x\(height)\n"
            }

            // EXIF data
            if let exif = properties[kCGImagePropertyExifDictionary as String] as? [String: Any] {
                if let date = exif[kCGImagePropertyExifDateTimeOriginal as String] {
                    mdContent += "DateTimeOriginal: \(date)\n"
                }
                if let date = exif[kCGImagePropertyExifDateTimeDigitized as String] {
                    mdContent += "CreateDate: \(date)\n"
                }
            }

            // TIFF data (artist, description)
            if let tiff = properties[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
                if let artist = tiff[kCGImagePropertyTIFFArtist as String] {
                    mdContent += "Artist: \(artist)\n"
                }
                if let desc = tiff[kCGImagePropertyTIFFImageDescription as String] {
                    mdContent += "Description: \(desc)\n"
                }
            }

            // IPTC data (keywords, caption)
            if let iptc = properties[kCGImagePropertyIPTCDictionary as String] as? [String: Any] {
                if let keywords = iptc[kCGImagePropertyIPTCKeywords as String] as? [String] {
                    mdContent += "Keywords: \(keywords.joined(separator: ", "))\n"
                }
                if let caption = iptc[kCGImagePropertyIPTCCaptionAbstract as String] {
                    mdContent += "Caption: \(caption)\n"
                }
            }

            // GPS data
            if let gps = properties[kCGImagePropertyGPSDictionary as String] as? [String: Any] {
                if let lat = gps[kCGImagePropertyGPSLatitude as String] as? Double,
                   let latRef = gps[kCGImagePropertyGPSLatitudeRef as String] as? String,
                   let lon = gps[kCGImagePropertyGPSLongitude as String] as? Double,
                   let lonRef = gps[kCGImagePropertyGPSLongitudeRef as String] as? String {
                    let latSign = latRef == "S" ? "-" : ""
                    let lonSign = lonRef == "W" ? "-" : ""
                    mdContent += "GPSPosition: \(latSign)\(lat), \(lonSign)\(lon)\n"
                }
            }
        }

        if mdContent.isEmpty {
            mdContent = "(No metadata available)"
        }

        return ConverterResult(markdown: mdContent.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
