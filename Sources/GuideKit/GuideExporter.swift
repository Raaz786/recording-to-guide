import Foundation

public enum GuideFormat: String, Sendable, CaseIterable {
    case markdown = "md"
    case html
}

/// Renders a guide as Markdown or HTML and writes it to disk.
public enum GuideExporter {
    /// Shown for a step that has no text yet.
    public static let placeholder = "Describe this step."

    public static func markdown(for guide: Guide) -> String {
        var lines = ["# \(guide.title)", ""]
        for step in guide.steps {
            lines += [
                "## Step \(step.number)", "",
                step.text.isEmpty ? "_\(placeholder)_" : step.text, "",
                "![Step \(step.number)](images/\(step.imageName))", "",
            ]
        }
        return lines.joined(separator: "\n")
    }

    /// One self-contained page. `images` maps each step's image name to its PNG data.
    public static func html(for guide: Guide, images: [String: Data]) -> String {
        var body = "<h1>\(escape(guide.title))</h1>\n"
        for step in guide.steps {
            let text = step.text.isEmpty ? "<em>\(placeholder)</em>" : escape(step.text)
            body += "<section>\n<h2>Step \(step.number)</h2>\n<p>\(text)</p>\n"
            if let data = images[step.imageName] {
                body += "<img alt=\"Step \(step.number)\" src=\"data:image/png;base64,\(data.base64EncodedString())\">\n"
            }
            body += "</section>\n"
        }
        return """
        <!doctype html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>\(escape(guide.title))</title>
        <style>
        body { font: 16px/1.5 -apple-system, system-ui, sans-serif; max-width: 860px; margin: 40px auto; padding: 0 16px; color: #1d1d1f; background: #ffffff; }
        h2 { margin-top: 40px; }
        img { max-width: 100%; border: 1px solid #d2d2d7; border-radius: 8px; }
        @media (prefers-color-scheme: dark) {
          body { color: #f5f5f7; background: #1d1d1f; }
          img { border-color: #424245; }
        }
        </style>
        </head>
        <body>
        \(body)</body>
        </html>

        """
    }

    /// Writes the guide into `folder`, creating it if needed, and returns the main file.
    /// Markdown: `guide.md` plus `images/`. HTML: `guide.html` only.
    @discardableResult
    public static func write(guide: Guide, images: [String: Data], to folder: URL, format: GuideFormat) throws -> URL {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        switch format {
        case .markdown:
            let imagesFolder = folder.appendingPathComponent("images")
            try files.createDirectory(at: imagesFolder, withIntermediateDirectories: true)
            for step in guide.steps {
                if let data = images[step.imageName] {
                    try data.write(to: imagesFolder.appendingPathComponent(step.imageName))
                }
            }
            let file = folder.appendingPathComponent("guide.md")
            try markdown(for: guide).write(to: file, atomically: true, encoding: .utf8)
            return file
        case .html:
            let file = folder.appendingPathComponent("guide.html")
            try html(for: guide, images: images).write(to: file, atomically: true, encoding: .utf8)
            return file
        }
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
