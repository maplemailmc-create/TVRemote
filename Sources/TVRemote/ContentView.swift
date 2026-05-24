import SwiftUI

struct ContentView: View {
    @Bindable var viewModel: TVRemoteViewModel

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.02, blue: 0.1)
                .ignoresSafeArea()

            if !viewModel.isConnected {
                devicePickerView
            } else {
                remoteControlView
            }
        }
        .alert("Connection Error", isPresented: Binding(
            get: { viewModel.connectionError != nil },
            set: { if !$0 { viewModel.connectionError = nil } }
        )) {
            Button("OK") { viewModel.connectionError = nil }
        } message: {
            Text(viewModel.connectionError ?? "")
        }
    }

    // MARK: - Device Picker

    private var devicePickerView: some View {
        VStack(spacing: 24) {
            Text("TV Remote")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(.white)

            if viewModel.isScanning {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(.cyan)
                    Text("Scanning network...")
                        .foregroundColor(.gray)
                }
                .padding(.vertical, 40)
            } else if viewModel.devices.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "tv.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.gray.opacity(0.5))
                        .padding(.bottom, 8)
                    Text("No TVs found")
                        .font(.headline)
                        .foregroundColor(.gray)
                }
                .padding(.vertical, 40)
            } else {
                discoveredDevicesList
            }

            Spacer()

            // Action buttons
            VStack(spacing: 12) {
                Button(action: { viewModel.startScanning() }) {
                    Label(viewModel.isScanning ? "Scanning..." : "Scan Network",
                          systemImage: "antenna.radiowaves.left.and.right")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(viewModel.isScanning ? Color.gray : Color.cyan)
                        .foregroundColor(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .font(.headline)
                }
                .disabled(viewModel.isScanning)

                Button(action: { viewModel.showManualEntry.toggle() }) {
                    Label("Enter IP Manually", systemImage: "keyboard")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.1))
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .font(.headline)
                }
            }
            .padding(.horizontal, 32)

            if viewModel.showManualEntry {
                manualEntryView
            }
        }
        .padding(.vertical, 40)
    }

    private var discoveredDevicesList: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(viewModel.devices) { device in
                    Button(action: { viewModel.connectToDevice(device) }) {
                        HStack(spacing: 16) {
                            Image(systemName: brandIcon(for: device.brand))
                                .font(.title2)
                                .foregroundColor(brandColor(for: device.brand))
                                .frame(width: 40, height: 40)
                                .background(brandColor(for: device.brand).opacity(0.15))
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(device.name)
                                    .font(.headline)
                                    .foregroundColor(.white)
                                Text(device.ipAddress)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }

                            Spacer()

                            brandBadge(for: device.brand)
                        }
                        .padding(16)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(brandColor(for: device.brand).opacity(0.3), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
        }
    }

    private var manualEntryView: some View {
        VStack(spacing: 12) {
            // Brand picker
            Picker("Brand", selection: $viewModel.selectedBrand) {
                ForEach(TVBrand.allCases, id: \.self) { brand in
                    Text(brand.rawValue).tag(brand)
                }
            }
            .pickerStyle(.segmented)
            .colorMultiply(.cyan)

            HStack(spacing: 12) {
                TextField("192.168.1.x", text: $viewModel.manualIP)
                    .textFieldStyle(.plain)
                    .keyboardType(.decimalPad)
                    .padding(12)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .foregroundColor(.white)

                TextField("Port", text: $viewModel.manualPort)
                    .textFieldStyle(.plain)
                    .keyboardType(.numberPad)
                    .frame(width: 80)
                    .padding(12)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .foregroundColor(.white)
            }

            Button(action: { viewModel.connectManually() }) {
                Text("Connect")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.green)
                    .foregroundColor(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .font(.headline)
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 32)
    }

    // MARK: - Remote Control

    private var remoteControlView: some View {
        VStack(spacing: 0) {
            // Top bar
            topBar

            Spacer()

            // Main remote layout
            VStack(spacing: 20) {
                // Power row
                powerRow

                // Volume & Channel row
                volumeChannelRow

                // D-Pad
                dPad

                // Media controls
                mediaControlsRow
            }
            .padding(.horizontal, 20)

            Spacer()

            // Connection info
            connectionInfo
        }
    }

    private var topBar: some View {
        HStack {
            Button(action: { viewModel.disconnect() }) {
                Image(systemName: "chevron.left")
                    .font(.title3)
                    .foregroundColor(.cyan)
                Text("Disconnect")
                    .foregroundColor(.cyan)
            }

            Spacer()

            VStack(spacing: 2) {
                Text(viewModel.selectedDevice?.name ?? "TV")
                    .font(.headline)
                    .foregroundColor(.white)
                Text(viewModel.selectedDevice?.ipAddress ?? "")
                    .font(.caption2)
                    .foregroundColor(.gray)
            }

            Spacer()

            Circle()
                .fill(Color.green)
                .frame(width: 10, height: 10)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private var powerRow: some View {
        HStack(spacing: 24) {
            Spacer()

            RemoteButton(icon: "power", label: "Power", color: .red) {
                viewModel.pressKey(.power)
            }

            RemoteButton(icon: "house.fill", label: "Home", color: .white) {
                viewModel.pressKey(.home)
            }

            RemoteButton(icon: "line.3.horizontal", label: "Menu", color: .white) {
                viewModel.pressKey(.menu)
            }

            RemoteButton(icon: "arrow.uturn.left", label: "Back", color: .white) {
                viewModel.pressKey(.back)
            }

            Spacer()
        }
    }

    private var volumeChannelRow: some View {
        HStack(spacing: 0) {
            // Volume
            VStack(spacing: 4) {
                Text("VOL")
                    .font(.caption2)
                    .foregroundColor(.gray)
                    .padding(.bottom, 2)
                RemoteButton(icon: "plus", label: "", color: .cyan, size: 44) {
                    viewModel.pressKey(.volumeUp)
                }
                RemoteButton(icon: "minus", label: "", color: .cyan, size: 44) {
                    viewModel.pressKey(.volumeDown)
                }
                RemoteButton(icon: "speaker.slash.fill", label: "", color: .cyan, size: 44) {
                    viewModel.pressKey(.mute)
                }
            }

            Spacer()

            // D-Pad + OK in center
            dPad

            Spacer()

            // Channel
            VStack(spacing: 4) {
                Text("CH")
                    .font(.caption2)
                    .foregroundColor(.gray)
                    .padding(.bottom, 2)
                RemoteButton(icon: "chevron.up", label: "", color: .orange, size: 44) {
                    viewModel.pressKey(.channelUp)
                }
                RemoteButton(icon: "chevron.down", label: "", color: .orange, size: 44) {
                    viewModel.pressKey(.channelDown)
                }
                RemoteButton(icon: "rectangle.grid.1x2.fill", label: "", color: .orange, size: 44) {
                    viewModel.pressKey(.inputHDMI1)
                }
            }
        }
        .padding(.horizontal, 20)
    }

    private var dPad: some View {
        VStack(spacing: 8) {
            RemoteButton(icon: "chevron.up", label: "", color: .white, size: 52) {
                viewModel.pressKey(.up)
            }

            HStack(spacing: 8) {
                RemoteButton(icon: "chevron.left", label: "", color: .white, size: 52) {
                    viewModel.pressKey(.left)
                }

                // OK button
                Button(action: { viewModel.pressKey(.select) }) {
                    Text("OK")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(width: 64, height: 64)
                        .background(Color.white)
                        .clipShape(Circle())
                }

                RemoteButton(icon: "chevron.right", label: "", color: .white, size: 52) {
                    viewModel.pressKey(.right)
                }
            }

            RemoteButton(icon: "chevron.down", label: "", color: .white, size: 52) {
                viewModel.pressKey(.down)
            }
        }
    }

    private var mediaControlsRow: some View {
        HStack(spacing: 16) {
            RemoteButton(icon: "backward.fill", label: "Rew", color: .white, size: 44) {
                viewModel.pressKey(.rewind)
            }

            RemoteButton(icon: "play.fill", label: "Play", color: .green, size: 56) {
                viewModel.pressKey(.play)
            }

            RemoteButton(icon: "pause.fill", label: "Pause", color: .yellow, size: 44) {
                viewModel.pressKey(.pause)
            }

            RemoteButton(icon: "stop.fill", label: "Stop", color: .red, size: 44) {
                viewModel.pressKey(.stop)
            }

            RemoteButton(icon: "forward.fill", label: "FF", color: .white, size: 44) {
                viewModel.pressKey(.fastForward)
            }
        }
    }

    private var connectionInfo: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color.green)
                .frame(width: 8, height: 8)
            Text("Connected")
                .font(.caption)
                .foregroundColor(.green)
            Text("•")
                .foregroundColor(.gray)
            Text(viewModel.selectedDevice?.brand.rawValue ?? "")
                .font(.caption)
                .foregroundColor(.gray)
        }
        .padding(.bottom, 16)
    }

    // MARK: - Helpers

    private func brandIcon(for brand: TVBrand) -> String {
        switch brand {
        case .lg: return "tv"
        case .samsung: return "tv.fill"
        case .roku: return "play.tv.fill"
        case .androidtv: return "tv.badge.wifi"
        }
    }

    private func brandColor(for brand: TVBrand) -> Color {
        switch brand {
        case .lg: return .cyan
        case .samsung: return .blue
        case .roku: return .purple
        case .androidtv: return .green
        }
    }

    private func brandBadge(for brand: TVBrand) -> some View {
        Text(brand.rawValue)
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundColor(brandColor(for: brand))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(brandColor(for: brand).opacity(0.15))
            .clipShape(Capsule())
    }
}

// MARK: - Remote Button

struct RemoteButton: View {
    let icon: String
    let label: String
    let color: Color
    var size: CGFloat = 56
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: size * 0.35))
                if !label.isEmpty {
                    Text(label)
                        .font(.system(size: size * 0.18))
                }
            }
            .frame(width: size, height: size)
            .foregroundColor(color)
            .background(color.opacity(0.12))
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(color.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
