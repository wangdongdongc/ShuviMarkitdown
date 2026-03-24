import Foundation

// MARK: - Plain Text

let PLAIN_TEST = ["hello world", "hi there", "bye bye"]

// MARK: - HTML

let BLOG_TEST_URL = "https://microsoft.github.io/autogen/blog/2023/04/21/LLM-tuning-math"
let BLOG_TEST_STRINGS = [
    "Large language models (LLMs) are powerful tools that can generate natural language texts for various applications, such as chatbots, summarization, translation, and more. GPT-4 is currently the state of the art LLM in the world. Is model selection irrelevant? What about inference parameters?",
    "an example where high cost can easily prevent a generic complex",
]

// MARK: - IPYNB

let IPYNB_TEST_STRINGS = [
    "Test Notebook",
    "## Code Cell Below",
    "print(42)",
    "print('markitdown')",
]

// MARK: - PDF

let PDF_TEST_STRINGS = [
    "While there is contemporaneous exploration of multi-agent approaches",
]

// MARK: - DOCX

let DOCX_TEST_STRINGS = [
    "314b0a30-5b04-470b-b9f7-eed2c2bec74a",
    "49e168b7-d2ae-407f-a055-2167576f39a1",
    "d666f1f7-46cb-42bd-9a39-9a39cf2a509f",
    "Abstract",
    "Introduction",
    "AutoGen: Enabling Next-Gen LLM Applications via Multi-Agent Conversation",
]

let DOCX_COMMENT_TEST_STRINGS = [
    "314b0a30-5b04-470b-b9f7-eed2c2bec74a",
    "49e168b7-d2ae-407f-a055-2167576f39a1",
    "d666f1f7-46cb-42bd-9a39-9a39cf2a509f",
    "Abstract",
    "Introduction",
    "AutoGen: Enabling Next-Gen LLM Applications via Multi-Agent Conversation",
]

// MARK: - XLSX

let XLSX_TEST_STRINGS = [
    "09060124-b5e7-4717-9d07-3c046eb",
    "6ff4173b-42a5-4784-9b19-f49caff4d93d",
    "affc7dad-52dc-4b98-9b5d-51e65d8a8ad0",
]

// MARK: - Image (EXIF)

let JPG_TEST_EXIFTOOL: [String: String] = [
    "Artist": "AutoGen Authors",
    "Description": "AutoGen enables diverse LLM-based applications",
    "ImageSize": "1615x1967",
    "DateTimeOriginal": "2024:03:14 22:10:00",
]

// MARK: - ZIP (reuses DOCX test strings)
