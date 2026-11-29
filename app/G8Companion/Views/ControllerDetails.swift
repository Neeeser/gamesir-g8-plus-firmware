import GameController
import SwiftUI

struct ControllerDetails: View {
    @Environment(AppModel.self) private var model
    @Environment(ControllerMonitor.self) private var monitor
    @State private var strength: Float = 0.8
    @State private var check = ServiceCheck()
    @State private var rumbleMessage: String?
    #if os(iOS) && targetEnvironment(simulator)
    @State private var virtualController: GCVirtualController?
    #endif

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Picker("Build", selection: $model.firmware) {
                    Text("Not set").tag("")
                    ForEach(Builds.known, id: \.self) { Text($0).tag($0) }
                    if !model.firmware.isEmpty && !Builds.known.contains(model.firmware) {
                        Text(model.firmware).tag(model.firmware)
                    }
                }
            } header: {
                Text("Firmware on the controller")
            } footer: {
                Text("Pick it after each flash. Saved with every log along with Bluetooth or USB, so runs can be compared.")
            }

            Section {
                Button(check.running ? "Checking…" : "Check the controller's services") { check.start() }
                    .disabled(check.running)
                if check.status != "Not started" { Text(check.status).foregroundStyle(.secondary) }
                ForEach(check.services) { svc in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(svc.id).font(.callout.weight(.semibold))
                        ForEach(svc.characteristics, id: \.self) { Text($0).font(.caption.monospaced()) }
                    }
                }
                ForEach(Array(check.log.enumerated()), id: \.offset) { _, line in Text(line).font(.caption.monospaced()) }
            } header: {
                Text("Bluetooth LE services")
            } footer: {
                Text("Shows whether this device can reach the controller's update and settings services. In Xbox mode the controller may not show this side; try Android mode (Home + A, yellow light). It only reads; nothing is sent to the controller.")
            }

            Section("Connected") {
                NoControllerNote()
                if monitor.controllers.count > 1 {
                    Picker("Controller", selection: Binding(
                        get: { monitor.current.map(ObjectIdentifier.init) },
                        set: { id in monitor.select(monitor.controllers.first { ObjectIdentifier($0) == id }) })) {
                        ForEach(monitor.controllers, id: \.self) { c in
                            Text(c.vendorName ?? "Controller").tag(Optional(ObjectIdentifier(c)))
                        }
                    }
                }
                if let c = monitor.current {
                    let info = monitor.info(c)
                    LabeledContent("Name", value: info.name)
                    LabeledContent("Type", value: info.category)
                    LabeledContent("Connection", value: Connection.of(name: info.name))
                    LabeledContent("Buttons shown as", value: Identity(category: info.category, inputs: info.inputNames).glyphs)
                    if let p = info.batteryPercent {
                        LabeledContent("Battery", value: "\(p)%" + (info.batteryState.map { ", \($0)" } ?? ""))
                    }
                    LabeledContent("Paddles", value: Identity(category: info.category, inputs: info.inputNames).paddles)
                }
            }

            if let c = monitor.current {
                Section {
                    let places = model.rumble.localities(of: c)
                    Slider(value: $strength, in: 0.1...1) { Text("Strength") }
                    HStack {
                        rumbleButton("Left", c, .leftHandle, enabled: places.contains(.leftHandle))
                        rumbleButton("Right", c, .rightHandle, enabled: places.contains(.rightHandle))
                        rumbleButton("Both", c, .handles, enabled: places.contains(.handles) || places.contains(.default))
                    }
                    .buttonStyle(.bordered)
                    if let rumbleMessage { Text(rumbleMessage).foregroundStyle(.secondary) }
                    if places.isEmpty { Text("This controller reports no rumble motors to the system.").foregroundStyle(.secondary) }
                } header: {
                    Text("Rumble")
                }

                Section("Rumble positions the system reports") {
                    let places = monitor.info(c).rumbleLocalities ?? []
                    Text(places.isEmpty ? "None" : places.joined(separator: ", ")).font(.callout)
                }

                Section("Every element, with the names the system gives it") {
                    ForEach(monitor.info(c).elements ?? [], id: \.self) { Text($0).font(.caption.monospaced()) }
                }

                Section("Inputs the system sees") {
                    Text(monitor.reported.joined(separator: ", "))
                        .font(.callout)
                        .textSelection(.enabled)
                }
            }

            #if os(iOS) && targetEnvironment(simulator)
            Section("Simulator") {
                Toggle("On-screen controller", isOn: Binding(
                    get: { virtualController != nil },
                    set: { on in
                        if on {
                            let config = GCVirtualController.Configuration()
                            config.elements = [GCInputLeftThumbstick, GCInputRightThumbstick, GCInputButtonA, GCInputButtonB,
                                               GCInputButtonX, GCInputButtonY, GCInputLeftShoulder, GCInputRightShoulder,
                                               GCInputLeftTrigger, GCInputRightTrigger, GCInputDirectionPad]
                            let v = GCVirtualController(configuration: config)
                            v.connect()
                            virtualController = v
                        } else {
                            virtualController?.disconnect()
                            virtualController = nil
                        }
                    }))
            }
            #endif
        }
        .formStyle(.grouped)
        .navigationTitle("Controller details")
    }

    private func rumbleButton(_ title: String, _ c: GCController, _ place: GCHapticsLocality, enabled: Bool) -> some View {
        Button(title) { rumbleMessage = model.rumble.pulse(c, locality: enabled ? place : .default, strength: strength) }
    }
}
