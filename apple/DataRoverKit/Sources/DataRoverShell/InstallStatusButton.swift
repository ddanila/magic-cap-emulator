import DataRoverWeb
import SwiftUI

/// A toolbar item on Mac and a rail button on iOS. Inspecting or dismissing
/// status never changes the emulator's pause state.
public struct InstallStatusButton: View {
    @ObservedObject private var session: EmulatorSession
    @State private var showsStatus = false

    public init(session: EmulatorSession) {
        self.session = session
    }

    private var symbol: String {
        if session.packageFailed { return "exclamationmark.circle" }
        if case .failed = session.webBrowserSetup { return "exclamationmark.circle" }
        if case .installed = session.webBrowserSetup { return "checkmark.circle" }
        return "arrow.down.circle"
    }

    public var body: some View {
        Button { showsStatus.toggle() } label: {
            HStack(spacing: 6) {
                if session.browserInstallBusy || session.installing {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: symbol)
                }
                #if os(macOS)
                Text(session.installStatusTitle)
                    .lineLimit(1)
                #endif
            }
        }
        .accessibilityLabel("Package installation: \(session.installStatusTitle)")
        .help("Show installation progress and next steps")
        .popover(isPresented: $showsStatus, arrowEdge: .top) {
            InstallStatusPopover(session: session, close: { showsStatus = false })
                .presentationCompactAdaptation(.popover)
        }
    }
}

private struct InstallStatusPopover: View {
    @ObservedObject var session: EmulatorSession
    let close: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(session.installStatusTitle).font(.headline)
                    Spacer()
                    Button("Close", systemImage: "xmark", action: close)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .help("Close installation status")
                }
                if session.installing {
                    ProgressView(value: session.installProgress >= 0 ? Double(session.installProgress) / 100 : nil)
                        .accessibilityLabel("Package transfer")
                } else if session.webBrowserSetup == .downloading {
                    ProgressView("Downloading packages…")
                }
                if !session.packageMessage.isEmpty {
                    Text(session.packageMessage)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Install Web Browser and its supporting packages, or choose Load package in the controls to install your own.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                if session.webBrowserSetup != .idle {
                    Divider()
                    ForEach(BrowserPackages.all, id: \.name) { package in
                        HStack {
                            Image(systemName: packageSymbol(package.name))
                                .foregroundStyle(session.installedBrowserPackages.contains(package.name) ? Color.green : Color.secondary)
                            Text(package.displayName)
                            Spacer()
                            if session.installedBrowserPackages.contains(package.name) {
                                Text("Transferred").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .font(.callout)
                    }
                }
                switch session.webBrowserSetup {
                case .failed:
                    Button("Retry unfinished packages") { session.installWebBrowser() }
                        .buttonStyle(.borderedProminent)
                        .disabled(session.installing)
                case .installed:
                    Divider()
                    BrowserSetupInstructions()
                case .idle:
                    Button("Install Web Browser") { session.installWebBrowser() }
                        .disabled(session.handle == nil || session.installing)
                case .downloading, .installing, .needsRelaunch:
                    EmptyView()
                }
            }
            .padding(20)
        }
        .frame(width: 360)
        .frame(maxHeight: 420)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func packageSymbol(_ name: String) -> String {
        if session.installedBrowserPackages.contains(name) { return "checkmark.circle.fill" }
        if case .installing(let active) = session.webBrowserSetup, active == name { return "arrow.down.circle" }
        if case .failed = session.webBrowserSetup { return "circle.dashed" }
        return "circle"
    }
}

struct BrowserSetupInstructions: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Finish setup in Magic Cap").font(.subheadline.bold())
            Text("1. Downtown, open the Internet Center and add a provider.")
            Text("2. Add EtherLink LAN with address 10.0.2.15.")
            Text("3. Set the provider’s home location to EtherLink LAN.")
            Text("4. Open Web Browser at http://10.0.2.2/")
        }
        .font(.callout)
        .fixedSize(horizontal: false, vertical: true)
    }
}
