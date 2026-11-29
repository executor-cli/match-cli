import Testing
@testable import ExecutorCore

struct MarkdownServiceTests {
    @Test
    func `make text appends raw string verbatim`() {
        let result = MarkdownService.Factory.makeDefault()
            .makeText("| File | Change |\n|---|---|\n")
            .build()

        #expect(result == "| File | Change |\n|---|---|\n")
    }

    @Test
    func `make text composes with other builders`() {
        let result = MarkdownService.Factory.makeDefault()
            .makeTitle("Title", type: .title2)
            .makeLineBreak(count: 1)
            .makeText("raw-markdown-block")
            .build()

        #expect(result.hasPrefix("## Title"))
        #expect(result.hasSuffix("raw-markdown-block"))
    }
}
