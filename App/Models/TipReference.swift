/// One tip of one scanned location. The same tip can come up for several
/// locations, so its id alone does not tell them apart.
struct TipReference: Hashable {
    let rootPath: String
    let tipID: String
}
