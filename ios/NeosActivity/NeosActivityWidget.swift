import ActivityKit
import SwiftUI
import WidgetKit

@main
struct NeosActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: NeosActivityAttributes.self) { context in
      comet(context, size: 30)
        .padding(12)
        .frame(maxWidth: .infinity)
        .activityBackgroundTint(.black)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.center) {
          comet(context, size: 28)
        }
      } compactLeading: {
        comet(context, size: 19)
      } compactTrailing: {
        Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
      } minimal: {
        comet(context, size: 18)
      }
    }
  }

  private func comet(_ context: ActivityViewContext<NeosActivityAttributes>, size: CGFloat) -> some View {
    CometArrival(size: size, status: context.state.status,
                 style: context.state.style, stale: context.isStale)
  }
}

private struct CometArrival: View {
  let size: CGFloat
  let status: NeosActivityTunnelStatus
  let style: NeosCometStyle
  let stale: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var insertion: AnyTransition {
    if reduceMotion { return .opacity }
    let motion: AnyTransition
    switch style {
    case .classic: motion = .move(edge: .leading)
    case .spiral: motion = .scale(scale: 0.3)
    case .waves: motion = .move(edge: .bottom)
    case .orbits: motion = .move(edge: .trailing)
    }
    return motion.combined(with: .opacity)
  }

  var body: some View {
    ZStack {
      Comet(size: size, style: style, status: status, stale: stale)
        .id(status)
        .transition(.asymmetric(insertion: insertion, removal: .identity))
    }
    .frame(width: size, height: size)
    .clipped()
    .animation(reduceMotion ? nil : .easeOut(duration: 0.55), value: status)
  }
}

private struct Comet: View {
  let size: CGFloat
  let style: NeosCometStyle
  let status: NeosActivityTunnelStatus
  let stale: Bool

  private var color: Color {
    switch status {
    case .connecting: return Color(red: 1, green: 0.79, blue: 0.19)
    case .connected: return Color(red: 0.31, green: 0.95, blue: 0.46)
    case .lost: return Color(red: 1, green: 0.26, blue: 0.30)
    }
  }

  var body: some View {
    Canvas { context, bounds in
      let scale = bounds.width / 24
      func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * scale, y: y * scale)
      }
      func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: (x - radius) * scale, y: (y - radius) * scale,
                              width: 2 * radius * scale, height: 2 * radius * scale))
      }
      let origin: CGPoint
      switch style {
      case .classic: origin = point(2, 20)
      case .spiral: origin = point(7, 16)
      case .waves: origin = point(2, 18)
      case .orbits: origin = point(4, 17)
      }
      let tail = Path { path in
        path.move(to: origin)
        switch style {
        case .classic:
          path.addQuadCurve(to: point(17, 7), control: point(13, 20))
        case .spiral:
          path.addQuadCurve(to: point(9, 12), control: point(5, 10))
          path.addCurve(to: point(17, 7), control1: point(17, 18), control2: point(11, 5))
        case .waves:
          path.addCurve(to: point(9, 13), control1: point(5, 10), control2: point(7, 9))
          path.addCurve(to: point(17, 7), control1: point(12, 18), control2: point(14, 14))
        case .orbits:
          path.addCurve(to: point(17, 7), control1: point(0, 7), control2: point(9, 1))
        }
      }
      let ink: GraphicsContext.Shading = .linearGradient(
        Gradient(colors: [color.opacity(0.15), color]), startPoint: origin, endPoint: point(17, 7))
      context.stroke(tail, with: ink,
                     style: StrokeStyle(lineWidth: 1.8 * scale, lineCap: .round, lineJoin: .round))
      context.fill(dot(17, 7, 5), with: .color(color.opacity(0.26)))
      context.fill(dot(17, 7, 3.3), with: .color(color))
      context.fill(dot(17, 7, 1.55), with: .color(.white))
    }
    .frame(width: size, height: size)
    .opacity(stale ? 0.45 : 1)
    .accessibilityLabel("NEOS VPN")
  }
}
