import Foundation

struct ChartZoomState {
    var scale = 1.0
    var offset = 0.0

    var isZoomed: Bool {
        scale > 1.001 || offset > 0.5
    }

    func visibleDomain(
        start: Double,
        end: Double,
        minimumSpan: Double
    ) -> ClosedRange<Double> {
        let domainSpan = max(0.001, end - start)
        let clampedMinimumSpan = min(max(0.001, minimumSpan), domainSpan)
        let maximumScale = max(1, domainSpan / clampedMinimumSpan)
        let visibleSpan = domainSpan / min(max(scale, 1), maximumScale)
        let maximumOffset = max(0, domainSpan - visibleSpan)
        let clampedOffset = min(max(offset, 0), maximumOffset)
        return (start + clampedOffset)...(start + clampedOffset + visibleSpan)
    }

    mutating func magnify(
        by factor: Double,
        start: Double,
        end: Double,
        minimumSpan: Double
    ) {
        guard factor.isFinite, factor > 0 else { return }
        let domainSpan = max(0.001, end - start)
        let clampedMinimumSpan = min(max(0.001, minimumSpan), domainSpan)
        let maximumScale = max(1, domainSpan / clampedMinimumSpan)
        let oldScale = min(max(scale, 1), maximumScale)
        let center = offset + domainSpan / oldScale / 2
        scale = min(max(oldScale * factor, 1), maximumScale)
        let visibleSpan = domainSpan / scale
        offset = min(max(center - visibleSpan / 2, 0), domainSpan - visibleSpan)
    }

    mutating func pan(
        by translation: Double,
        plotWidth: Double,
        originOffset: Double,
        start: Double,
        end: Double,
        minimumSpan: Double
    ) {
        guard scale > 1.001, plotWidth > 0 else { return }
        let domainSpan = max(0.001, end - start)
        let clampedMinimumSpan = min(max(0.001, minimumSpan), domainSpan)
        let maximumScale = max(1, domainSpan / clampedMinimumSpan)
        let visibleSpan = domainSpan / min(max(scale, 1), maximumScale)
        let maximumOffset = max(0, domainSpan - visibleSpan)
        offset = min(
            max(originOffset - translation / plotWidth * visibleSpan, 0),
            maximumOffset
        )
    }

    mutating func reset() {
        scale = 1
        offset = 0
    }
}
