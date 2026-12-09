import SwiftUI

/// Wrapping flow layout for one-tap category chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let maxProposal = ProposedViewSize(width: maxWidth.isFinite ? maxWidth : nil, height: nil)
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let measured = subview.sizeThatFits(maxProposal)
            let size = CGSize(width: min(measured.width, maxWidth), height: measured.height)
            if currentX > 0 && currentX + spacing + size.width > maxWidth {
                currentY += rowHeight + spacing
                currentX = 0
                rowHeight = 0
            }
            currentX = currentX == 0 ? size.width : currentX + spacing + size.width
            totalWidth = max(totalWidth, currentX)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxWidth, totalWidth), height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        let maxProposal = ProposedViewSize(width: maxWidth, height: nil)
        var currentX: CGFloat = 0
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let measured = subview.sizeThatFits(maxProposal)
            let size = CGSize(width: min(measured.width, maxWidth), height: measured.height)
            if currentX > 0 && currentX + spacing + size.width > maxWidth {
                currentY += rowHeight + spacing
                currentX = 0
                rowHeight = 0
            }
            let x = bounds.minX + (currentX == 0 ? 0 : currentX + spacing)
            subview.place(at: CGPoint(x: x, y: currentY), proposal: ProposedViewSize(size))
            currentX = currentX == 0 ? size.width : currentX + spacing + size.width
            rowHeight = max(rowHeight, size.height)
        }
    }
}
