import SwiftUI
import AppKit
import ServiceManagement

struct MenuContentView: View {
    @ObservedObject var ble: BLEManager

    @State private var isOn = true
    @State private var color = Color(red: 1, green: 0.4, blue: 0)
    @State private var brightness = 100.0
    @State private var temperature = 50.0
    @State private var launchAtLogin = (SMAppService.mainApp.status == .enabled)

    private let presets: [(String, Color)] = [
        ("Red", Color(red: 1, green: 0, blue: 0)), ("Orange", Color(red: 1, green: 0.30, blue: 0)),
        ("Yellow", Color(red: 1, green: 0.78, blue: 0)), ("Green", Color(red: 0, green: 1, blue: 0)),
        ("Spring", Color(red: 0, green: 1, blue: 0.5)), ("Cyan", Color(red: 0, green: 1, blue: 1)),
        ("Sky", Color(red: 0, green: 0.55, blue: 1)), ("Blue", Color(red: 0, green: 0, blue: 1)),
        ("Purple", Color(red: 0.6, green: 0, blue: 1)), ("Magenta", Color(red: 1, green: 0, blue: 1)),
        ("Pink", Color(red: 1, green: 0.24, blue: 0.55)), ("White", Color(red: 1, green: 1, blue: 1)),
    ]

    private let swatchCols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            Divider()
            powerButton
            colorSection
            sliderRow(icon: "sun.max", value: $brightness, label: "\(Int(brightness))%") { v in
                isOn = true; ble.send(LEDProtocol.brightness(Int(v)))
            }
            sliderRow(icon: "thermometer.medium", value: $temperature, label: "\(Int(temperature))%") { v in
                isOn = true; ble.send(LEDProtocol.temperature(Int(v)))
            }
            soundSection
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 300)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "lightbulb.fill").foregroundStyle(.yellow)
            Text("LED Control").font(.headline)
            Spacer()
            Circle().fill(ble.connected ? Color.green : Color.red).frame(width: 8, height: 8)
            Text(ble.status).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var powerButton: some View {
        Button {
            isOn.toggle(); ble.send(LEDProtocol.power(isOn))
        } label: {
            Label(isOn ? "On" : "Off", systemImage: isOn ? "power.circle.fill" : "power.circle")
                .frame(maxWidth: .infinity)
        }
        .controlSize(.large)
        .buttonStyle(.borderedProminent)
        .tint(isOn ? .green : .gray)
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ColorPicker("Color", selection: $color, supportsOpacity: false)
                .onChange(of: color) { newValue in
                    let c = rgb(from: newValue)
                    isOn = true
                    ble.send(LEDProtocol.color(c.0, c.1, c.2))
                }
            LazyVGrid(columns: swatchCols, spacing: 8) {
                ForEach(presets, id: \.0) { name, c in
                    Button {
                        color = c
                        let r = rgb(from: c)
                        isOn = true
                        ble.send(LEDProtocol.color(r.0, r.1, r.2))
                    } label: {
                        RoundedRectangle(cornerRadius: 7)
                            .fill(c)
                            .frame(height: 26)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(.white.opacity(0.15)))
                    }
                    .buttonStyle(.plain)
                    .help(name)
                }
            }
        }
    }

    private func sliderRow(icon: String, value: Binding<Double>, label: String,
                          onChange: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(.secondary).frame(width: 18)
            Slider(value: value, in: 1...100).onChange(of: value.wrappedValue) { v in onChange(v) }
            Text(label).font(.callout).monospacedDigit().frame(width: 40, alignment: .trailing)
        }
    }

    private var soundSection: some View {
        HStack {
            Label("Sound reactive", systemImage: "waveform").font(.callout)
            Spacer()
            Button("On") { isOn = true; ble.send(LEDProtocol.mic(1)) }
            Button("Off") { ble.send(LEDProtocol.mic(0)) }
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { on in
                    do { on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
                    catch { launchAtLogin = (SMAppService.mainApp.status == .enabled) }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            HStack {
                Button { ble.reconnect() } label: { Label("Reconnect", systemImage: "arrow.clockwise") }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }
        }
    }

    // MARK: helpers
    private func rgb(from color: Color) -> (Int, Int, Int) {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? .white
        return (Int((ns.redComponent * 255).rounded()),
                Int((ns.greenComponent * 255).rounded()),
                Int((ns.blueComponent * 255).rounded()))
    }
}
