import AppKit

struct SystemMacPasteboard: MacPasteboard {
    func replaceContents(with text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func replaceContents(withPNG data: Data) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(data, forType: .png)
        if let tiff = NSImage(data: data)?.tiffRepresentation {
            NSPasteboard.general.setData(tiff, forType: .tiff)
        }
    }
}
