import CGtk

/// The characters from " " to "~" side by side, one cell each, in the desktop's
/// monospaced font, as `Raster` wants them: what CoreText draws on a Mac.
func glyphs(cw: Int, ch: Int) -> Raster.Atlas? {
    let w = cw * 96
    guard let surface = cairo_image_surface_create(CAIRO_FORMAT_A8, Int32(w), Int32(ch)) else { return nil }
    defer { cairo_surface_destroy(surface) }
    let cr = cairo_create(surface)
    defer { cairo_destroy(cr) }
    cairo_select_font_face(cr, "monospace", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL)
    // size the font so that one advance is exactly one cell
    cairo_set_font_size(cr, 100)
    var probe = cairo_text_extents_t()
    cairo_text_extents(cr, "0", &probe)
    let ratio = probe.x_advance > 1 ? probe.x_advance / 100 : 0.6
    cairo_set_font_size(cr, Double(cw) / ratio)
    var font = cairo_font_extents_t()
    cairo_font_extents(cr, &font)
    // cairo measures down from the top
    let baseline = ((Double(ch) - (font.ascent + font.descent)) / 2 + font.ascent).rounded()
    var options = cairo_font_options_create()
    cairo_font_options_set_antialias(options, CAIRO_ANTIALIAS_GRAY)
    cairo_font_options_set_hint_style(options, CAIRO_HINT_STYLE_NONE)
    cairo_set_font_options(cr, options)
    cairo_font_options_destroy(options)
    options = nil
    cairo_set_source_rgba(cr, 1, 1, 1, 1)
    for i in 1..<95 {
        cairo_save(cr)
        cairo_rectangle(cr, Double(i * cw), 0, Double(cw), Double(ch))
        cairo_clip(cr)
        cairo_move_to(cr, Double(i * cw), baseline)
        cairo_show_text(cr, String(UnicodeScalar(UInt8(32 + i))))
        cairo_restore(cr)
    }
    cairo_surface_flush(surface)
    guard let data = cairo_image_surface_get_data(surface) else { return nil }
    let stride = Int(cairo_image_surface_get_stride(surface))
    var coverage = [UInt8](repeating: 0, count: w * ch)
    for y in 0..<ch {
        for x in 0..<w { coverage[y * w + x] = data[y * stride + x] }
    }
    return Raster.Atlas(cellW: cw, cellH: ch, coverage: coverage)
}
