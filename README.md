# ShuviMarkitdown

A Swift library for converting various document formats to Markdown. Inspired by Microsoft's markitdown.

## Supported Formats

- Plain Text (.txt, .csv, .md, .json, .xml, .yaml, .py, .swift, .go, and 30+ more)
- HTML (.html, .htm) with full GFM support (tables, strikethrough, task lists)
- PDF with text extraction and page separators
- DOCX (paragraphs, headings, bold/italic, hyperlinks, tables, lists)
- XLSX (multi-sheet, shared strings, sparse cells)
- IPYNB (Jupyter notebooks with markdown, code, and raw cells)
- Images (EXIF metadata from .jpg, .png, .heic, .webp, etc.)
- ZIP (recursive extraction and conversion)
- URLs (fetches and converts remote HTML pages)

## Requirements

- macOS 13+
- Swift 6.0+

## Dependencies

- ZIPFoundation for ZIP archive reading (DOCX, XLSX, ZIP)
- html-to-markdown-swift for HTML-to-Markdown conversion with GFM support

## License

MIT
