// A stand-in for Foundation in the browser build, compiled as a module of that name.
//
// The real one adds 55 MB to the page, and the scenes use three things of it: the C library's
// arithmetic, a formatted string and a capitalized word. When the engine comes to use something
// else of Foundation, this build stops with "cannot find": it goes here, or stays out of common/.

@_exported import WASILibc

extension String {
    public init(format: String, _ arguments: CVarArg...) {
        var text = [CChar](repeating: 0, count: 256)
        _ = withVaList(arguments) { vsnprintf(&text, text.count, format, $0) }
        self = String(cString: text)
    }

    public var capitalized: String { prefix(1).uppercased() + dropFirst().lowercased() }
}
