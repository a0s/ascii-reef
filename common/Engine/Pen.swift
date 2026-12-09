import Foundation

/// What an animal draws itself with: surfaces, threads and dots, each in one of its parts. It writes no character and
/// no colour: `Creature.cell` chooses them afterwards from what was kept in each cell.
struct Pen {
    /// the eye it is drawn for: the one the picture is seen with, or the light's when the scene works out the shadows
    let cam: Camera
    private let buf: CellBuffer
    private let ids: Ids
    private let veteran: Bool

    init(_ buf: CellBuffer, _ cam: Camera, ids: Ids, veteran: Bool) {
        self.buf = buf
        self.cam = cam
        self.ids = ids
        self.veteran = veteran
    }

    /// A triangle of points projected with `cam`. `part` is one of `Species.parts`, from 0: each part gets a rim of
    /// its own where it lies on another.
    @inline(__always) func surface(_ a: Vtx, _ b: Vtx, _ c: Vtx, part: Int = 0) {
        buf.tri(a, b, c, mat: Mat.creature, oid: ids.oid(part))
    }

    /// A line thinner than a cell between two projected points, its light going from `lumA` to `lumB`: it keeps a
    /// limb narrower than a cell from breaking up.
    @inline(__always) func thread(_ a: V3, _ b: V3, lumA: Float, lumB: Float, par: V3, part: Int = 0) {
        buf.thread(a, b, mat: Mat.creature, oid: ids.oid(part), lumA: lumA, lumB: lumB, par: par)
    }

    /// One cell at a projected point, for a feature smaller than a cell.
    @inline(__always) func dot(_ s: V3, lum: Float, par: V3, part: Int = 0) {
        buf.dot(s, mat: Mat.creature, oid: ids.oid(part), lum: lum, par: par)
    }

    /// The object ids of one animal: its parts in order, in one run, or in two for the crab.
    struct Ids {
        private let first: Int
        private let split: Int
        private let gap: Int
        private let last: Int

        init(_ runs: [Range<Int>]) {
            precondition((1...2).contains(runs.count) && !runs[0].isEmpty, "an animal's object ids are one run or two")
            first = runs[0].lowerBound
            split = runs[0].count
            gap = runs.count == 2 ? runs[1].lowerBound - runs[0].upperBound : 0
            last = runs.reduce(0) { $0 + $1.count } - 1
        }

        /// a part out of range is the nearest there is
        @inline(__always) func oid(_ part: Int) -> UInt16 {
            let p = min(max(part, 0), last)
            return UInt16(truncatingIfNeeded: first + p + (p >= split ? gap : 0))
        }

        @inline(__always) func part(_ oid: UInt16) -> Int {
            let k = Int(oid) - first
            return k >= split ? k - gap : k
        }
    }

    /// Debt, to go with the next step: finished characters straight into the picture, as the fish still draws its
    /// fin rays and its small eye. Only the species that came with the project have it; nil for any other.
    var veteranGlyphs: Glyphs? { veteran ? Glyphs(buf: buf) : nil }

    struct Glyphs {
        fileprivate let buf: CellBuffer

        @inline(__always) func stroke(_ a: V3, _ b: V3, _ c: V3) { buf.stroke(a, b, c) }
        @inline(__always) func plot(_ s: V3, _ g: UInt8, _ c: V3) { buf.plot(s, g, c) }
    }
}

/// One cell of an animal, as `Creature.cell` is given it: what was kept there of what it drew.
struct Patch {
    /// where it is, in cells from the top left
    private(set) var col: Int
    private(set) var row: Int
    private let buf: CellBuffer
    private var i: Int
    private var ids: Pen.Ids

    init(_ buf: CellBuffer, _ col: Int, _ row: Int, ids: Pen.Ids) {
        self.buf = buf
        self.col = col
        self.row = row
        i = row * buf.cols + col
        self.ids = ids
    }

    /// the light of the surface here, interpolated: a number from 0 up
    var lum: Float { @inline(__always) get { buf.lum[i] } }
    /// what the vertices or the thread carried, interpolated
    var par: V3 { @inline(__always) get { buf.par[i] } }
    /// which of its parts, from 0
    var part: Int { @inline(__always) get { ids.part(buf.oid[i]) } }

    /// Whether the cell is on the visible rim of its part, and which way the rim runs: (gx, gy) points into the part.
    @inline(__always) func rim() -> (edge: Bool, gx: Float, gy: Float) { buf.rim(col, row) }

    /// `par` of the cell this many columns and rows away where that is of this part too, else of this cell.
    @inline(__always) func near(_ dc: Int, _ dr: Int) -> V3 {
        let cc = col + dc, rr = row + dr
        guard cc >= 0, rr >= 0, cc < buf.cols, rr < buf.rows else { return buf.par[i] }
        let j = rr * buf.cols + cc
        return buf.oid[j] == buf.oid[i] && buf.mat[j] == buf.mat[i] ? buf.par[j] : buf.par[i]
    }

    /// The one patch the scene moves from cell to cell as it goes through the picture, so that no cell makes its own.
    struct Cursor {
        private var patch: Patch

        init(_ buf: CellBuffer) { patch = Patch(buf, 0, 0, ids: Pen.Ids([0..<1])) }

        @inline(__always) mutating func cell(_ owner: Creature, _ c: Int, _ r: Int, _ i: Int, ids: Pen.Ids) -> (glyph: UInt8, color: V3) {
            patch.col = c
            patch.row = r
            patch.i = i
            patch.ids = ids
            return owner.cell(patch)
        }
    }
}
