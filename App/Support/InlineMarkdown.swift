import Foundation

extension AttributedString {
    /// Tip texts mark commands and file names with backticks; shows them as
    /// code, and the text as is when it is not valid Markdown.
    init(inlineMarkdown text: String) {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        self = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}
