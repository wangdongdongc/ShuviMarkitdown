import Foundation
import ShuviMarkitdown

/// Resolve test fixture path relative to this source file.
private func testFile(_ name: String) -> String {
    let thisFile = URL(fileURLWithPath: #filePath)
    let dir = thisFile.deletingLastPathComponent()
    return dir.appendingPathComponent("__files").appendingPathComponent(name).path
}

@main
struct TestRunner {
    static func main() async {
        var passed = 0
        var failed = 0
        var failures: [(String, String)] = []

        func check(_ condition: Bool, test: String, detail: String) {
            if condition {
                passed += 1
            } else {
                failed += 1
                failures.append((test, detail))
            }
        }

        func assertContains(_ text: String, strings: [String], test: String) {
            for s in strings {
                check(text.contains(s), test: test, detail: "Missing: \(s)")
            }
        }

        // --- Plain Text ---
        func testPlainText() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test.txt"))
            assertContains(result.markdown, strings: PLAIN_TEST, test: "PlainText")
        }

        // --- HTML ---
        func testHtml() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test_blog.html"))
            assertContains(result.markdown, strings: BLOG_TEST_STRINGS, test: "HTML")
        }

        // --- IPYNB ---
        func testIpynb() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test_notebook.ipynb"))
            assertContains(result.markdown, strings: IPYNB_TEST_STRINGS, test: "IPYNB")
        }

        // --- PDF ---
        func testPdf() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test.pdf"))
            assertContains(result.markdown, strings: PDF_TEST_STRINGS, test: "PDF")
        }

        // --- DOCX ---
        func testDocx() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test.docx"))
            assertContains(result.markdown, strings: DOCX_TEST_STRINGS, test: "DOCX")
        }

        func testDocxWithComment() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test_with_comment.docx"))
            assertContains(result.markdown, strings: DOCX_COMMENT_TEST_STRINGS, test: "DOCX+Comment")
        }

        // --- XLSX ---
        func testXlsx() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test.xlsx"))
            assertContains(result.markdown, strings: XLSX_TEST_STRINGS, test: "XLSX")
        }

        func testXlsxEmptySheets() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test_empty_sheets.xlsx"))
            assertContains(result.markdown, strings: XLSX_TEST_STRINGS, test: "XLSX+EmptySheets")
        }

        // --- Image EXIF ---
        func testImageExif() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test.jpg"))
            let text = result.markdown
            for (key, value) in JPG_TEST_EXIFTOOL {
                let target = "\(key): \(value)"
                check(text.contains(target), test: "Image EXIF", detail: "Missing: \(target)")
            }
        }

        // --- ZIP ---
        func testZip() async throws {
            let mid = MarkItDown()
            let result = try await mid.convert(testFile("test_files.zip"))
            assertContains(result.markdown, strings: DOCX_TEST_STRINGS, test: "ZIP")
        }

        // --- Buffer (Data) Conversion ---
        func testBufferConversion() async throws {
            let data = try Data(contentsOf: URL(fileURLWithPath: testFile("test_files.zip")))
            let mid = MarkItDown()
            let result = try await mid.convertData(data, fileExtension: ".zip")
            let text = result.markdown
            check(text.contains("test.docx"), test: "Buffer ZIP", detail: "Missing file reference")
            assertContains(text, strings: DOCX_TEST_STRINGS, test: "Buffer ZIP")
        }

        // --- Run all ---
        let tests: [(String, () async throws -> Void)] = [
            ("PlainText", testPlainText),
            ("HTML", testHtml),
            ("IPYNB", testIpynb),
            ("PDF", testPdf),
            ("DOCX", testDocx),
            ("DOCX+Comment", testDocxWithComment),
            ("XLSX", testXlsx),
            ("XLSX+EmptySheets", testXlsxEmptySheets),
            ("Image EXIF", testImageExif),
            ("ZIP", testZip),
            ("Buffer ZIP", testBufferConversion),
        ]

        for (name, test) in tests {
            let before = failed
            do {
                try await test()
                if failed == before {
                    print("  ✓ \(name)")
                } else {
                    print("  ✗ \(name)")
                }
            } catch {
                failed += 1
                failures.append((name, "threw: \(error)"))
                print("  ✗ \(name) — \(error)")
            }
        }

        print("\n\(passed) passed, \(failed) failed")
        if !failures.isEmpty {
            print("\nFailures:")
            for (test, detail) in failures {
                print("  [\(test)] \(detail)")
            }
        }

        if failed > 0 {
            exit(1)
        }
    }
}
