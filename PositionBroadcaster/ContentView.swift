import PositionBroadcasterCore
import Observation
import SwiftUI

struct ContentView: View {
  @Bindable var viewModel: AppViewModel

  var body: some View {
    ZStack {
      TelemetryGrid()
        .ignoresSafeArea()

      ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          HStack(alignment: .center, spacing: 16) {
            FixMark(size: 64)

            VStack(alignment: .leading, spacing: 4) {
              Text("Position Broadcaster")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

              Text("Ground-truth GPS publisher")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.7))
            }
          }

          ConnectionPill(
            title: viewModel.badgeTitle,
            detail: viewModel.statusDetail,
            tint: viewModel.badgeTint
          )

          Button {
            Task {
              await viewModel.toggleStreaming()
            }
          } label: {
          HStack {
            Image(systemName: viewModel.isStreaming ? "stop.fill" : "play.fill")
              .font(.system(size: 22, weight: .bold))

            Text(viewModel.isStreaming ? "Stop Streaming" : "Start Streaming")
              .font(.system(size: 20, weight: .semibold, design: .rounded))
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 22)
          .foregroundStyle(.black)
          .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
              .fill(viewModel.isStreaming ? Color(red: 0.97, green: 0.53, blue: 0.44) : Color(red: 0.46, green: 0.94, blue: 0.88))
          )
          .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
              .stroke(Color.white.opacity(0.2), lineWidth: 1)
          )
          .shadow(color: Color.black.opacity(0.22), radius: 18, x: 0, y: 10)
        }
        .buttonStyle(.plain)

          VStack(alignment: .leading, spacing: 16) {
            HStack {
              Text("Live Readout")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)

              Spacer()

              Text(viewModel.isStreaming ? "ACTIVE" : "IDLE")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(viewModel.isStreaming ? viewModel.badgeTint : Color.white.opacity(0.65))
            }

            TelemetryRow(label: "Device", value: viewModel.deviceID)
            TelemetryRow(label: "Timestamp", value: viewModel.lastFix?.timestamp ?? "Waiting for first fix")
            TelemetryRow(label: "Latitude", value: viewModel.lastFix.map { String(format: "%.6f", $0.lat) } ?? "-")
            TelemetryRow(label: "Longitude", value: viewModel.lastFix.map { String(format: "%.6f", $0.lon) } ?? "-")
            TelemetryRow(label: "Altitude", value: viewModel.lastFix.map { String(format: "%.2f m", $0.alt) } ?? "-")
          }
          .padding(20)
          .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
              .fill(Color.white.opacity(0.07))
          )
          .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
              .stroke(Color.white.opacity(0.09), lineWidth: 1)
          )

          VStack(alignment: .leading, spacing: 8) {
            Text("Location")
              .font(.system(size: 16, weight: .semibold, design: .rounded))
              .foregroundStyle(.white)

            Text(viewModel.locationDetail)
              .font(.system(size: 14, weight: .medium, design: .rounded))
              .foregroundStyle(Color.white.opacity(0.78))
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(18)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
              .fill(Color.black.opacity(0.18))
          )
        }
        .padding(24)
      }
    }
    .background(Color(red: 0.05, green: 0.08, blue: 0.11))
  }
}

private struct ConnectionPill: View {
  let title: String
  let detail: String
  let tint: Color

  var body: some View {
    HStack(alignment: .center, spacing: 14) {
      Circle()
        .fill(tint)
        .frame(width: 12, height: 12)
        .shadow(color: tint.opacity(0.8), radius: 6)

      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.system(size: 15, weight: .bold, design: .rounded))
          .foregroundStyle(.white)

        Text(detail)
          .font(.system(size: 13, weight: .medium, design: .rounded))
          .foregroundStyle(Color.white.opacity(0.7))
      }

      Spacer()
    }
    .padding(.horizontal, 18)
    .padding(.vertical, 14)
    .background(
      Capsule(style: .continuous)
        .fill(Color.white.opacity(0.09))
    )
    .overlay(
      Capsule(style: .continuous)
        .stroke(Color.white.opacity(0.12), lineWidth: 1)
    )
  }
}

private struct TelemetryRow: View {
  let label: String
  let value: String

  var body: some View {
    HStack {
      Text(label.uppercased())
        .font(.system(size: 11, weight: .bold, design: .rounded))
        .foregroundStyle(Color.white.opacity(0.45))
        .frame(width: 84, alignment: .leading)

      Text(value)
        .font(.system(size: 15, weight: .medium, design: .monospaced))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

private struct TelemetryGrid: View {
  var body: some View {
    GeometryReader { geometry in
      Canvas { context, size in
        let spacing: CGFloat = 28
        let gridColor = Color(red: 0.33, green: 0.94, blue: 0.87).opacity(0.08)

        var path = Path()
        stride(from: 0 as CGFloat, through: size.width, by: spacing).forEach { x in
          path.move(to: CGPoint(x: x, y: 0))
          path.addLine(to: CGPoint(x: x, y: size.height))
        }
        stride(from: 0 as CGFloat, through: size.height, by: spacing).forEach { y in
          path.move(to: CGPoint(x: 0, y: y))
          path.addLine(to: CGPoint(x: size.width, y: y))
        }

        context.stroke(path, with: .color(gridColor), lineWidth: 0.8)
      }
      .overlay(alignment: .topTrailing) {
        Circle()
          .fill(Color(red: 0.18, green: 0.67, blue: 0.63).opacity(0.35))
          .blur(radius: 60)
          .frame(width: geometry.size.width * 0.45, height: geometry.size.width * 0.45)
          .offset(x: geometry.size.width * 0.08, y: -geometry.size.width * 0.08)
      }
      .overlay(alignment: .bottomLeading) {
        Circle()
          .fill(Color(red: 0.10, green: 0.43, blue: 0.57).opacity(0.28))
          .blur(radius: 80)
          .frame(width: geometry.size.width * 0.55, height: geometry.size.width * 0.55)
          .offset(x: -geometry.size.width * 0.12, y: geometry.size.width * 0.1)
      }
    }
  }
}

private struct FixMark: View {
  let size: CGFloat

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
        .fill(Color(red: 0.10, green: 0.14, blue: 0.18))

      Circle()
        .stroke(Color(red: 0.46, green: 0.94, blue: 0.88), lineWidth: size * 0.08)
        .frame(width: size * 0.52, height: size * 0.52)

      Circle()
        .fill(Color(red: 0.46, green: 0.94, blue: 0.88))
        .frame(width: size * 0.12, height: size * 0.12)

      Rectangle()
        .fill(Color.white.opacity(0.85))
        .frame(width: size * 0.42, height: size * 0.02)

      Rectangle()
        .fill(Color.white.opacity(0.85))
        .frame(width: size * 0.02, height: size * 0.42)

      Circle()
        .stroke(Color.white.opacity(0.12), lineWidth: size * 0.02)
        .frame(width: size * 0.78, height: size * 0.78)
    }
    .frame(width: size, height: size)
  }
}
