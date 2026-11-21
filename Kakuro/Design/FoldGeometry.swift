import SwiftUI

/// Where an iPhone Duo's fold is dividing the window, if it is.
///
/// The fold is a reserved region of kind `.division`. While the device lies
/// flat it is inactive and zero wide, so there is nothing to avoid and this
/// returns nil: the flat inner display is one 669×951 canvas and the board may
/// cross the crease. Only a partly folded device (tabletop or book) reports an
/// active region, and then the board has to sit wholly on one side of it.
///
/// Read from the layout's own `GeometryProxy`, so the frame is in the
/// layout's coordinates. Everything older than 27.1, and every other device,
/// gets nil and the flat layout.
nonisolated struct ActiveFold: Equatable {
    /// The fold's band in the proxy's local coordinates.
    let frame: CGRect

    /// A horizontal band: the device is upright and folded (tabletop), with a
    /// top half and a bottom half.
    var isHorizontal: Bool { frame.width >= frame.height }

    @MainActor
    static func read(_ proxy: GeometryProxy) -> ActiveFold? {
        #if os(iOS)
        if #available(iOS 27.1, *) {
            let bounds = CGRect(origin: .zero, size: proxy.size)
            for region in proxy.reservedRegions(kind: .division) where region.isActive {
                let band = region.frame.intersection(bounds)
                // A fold that misses this view entirely (a sheet, a split
                // column on the other side) is not this layout's problem.
                if !band.isNull, !band.isEmpty { return ActiveFold(frame: band) }
            }
        }
        #endif
        #if DEBUG
        return debugFold(in: proxy.size)
        #else
        return nil
        #endif
    }

    #if DEBUG
    /// `-KakuroDebugFold` fakes a 34pt fold through the middle of the window,
    /// across the long side, so the folded layouts can be checked on a
    /// simulator that cannot fold. DEBUG only, string included.
    private static func debugFold(in size: CGSize) -> ActiveFold? {
        guard ProcessInfo.processInfo.arguments.contains("-KakuroDebugFold") else { return nil }
        let band: CGFloat = 34
        if size.height >= size.width {
            return ActiveFold(frame: CGRect(x: 0, y: size.height / 2 - band / 2,
                                            width: size.width, height: band))
        }
        return ActiveFold(frame: CGRect(x: size.width / 2 - band / 2, y: 0,
                                        width: band, height: size.height))
    }
    #endif
}
