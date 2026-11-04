//
//  YarnEditView.swift
//  Untitled3
//

import SwiftUI
import PhotosUI

struct YarnEditView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    let existing: YarnEntry?

    @State private var name = ""
    @State private var brand = ""
    @State private var weight: YarnWeight = .worsted
    @State private var customWeight = ""
    @State private var fiber = ""
    @State private var dyeLot = ""
    @State private var colorPresetName = YarnColorPreset.all[0].name
    @State private var amountText = ""
    @State private var unit: AmountUnit = .grams
    @State private var isLeftover = false
    @State private var notes = ""
    @State private var lowThresholdPct: Double?
    @State private var collectionChoice: String?
    @State private var newCollectionName = ""
    @State private var location = ""
    @State private var careText = ""
    @State private var priceText = ""
    @State private var currencySymbol = "$"
    @State private var photoFiles: [String] = []
    @State private var removedPhotoFiles: [String] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var cameraErrorText: String?
    @State private var loadedExisting = false

    private var amountValue: Double? {
        let trimmed = amountText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let value = Double(trimmed.replacingOccurrences(of: ",", with: ".")) else {
            return nil
        }
        return value >= 0 ? value : nil
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && amountValue != nil
    }

    /// True for a brand-new entry or a draft (e.g. a wishlist item moving into
    /// the stash) that carries an id but isn't stored yet.
    private var isUnstoredDraft: Bool {
        guard let existing else { return true }
        return store.entry(id: existing.id) == nil
    }

    var body: some View {
        NavigationStack {
            Form {
                detailsSection
                priceSection
                colorSection
                amountSection
                lowReminderSection
                photosSection
                notesSection
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(isUnstoredDraft ? "Add Yarn" : "Edit Yarn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(.body.weight(.semibold))
                        .disabled(!canSave)
                }
            }
            .onAppear { populate() }
            .onChange(of: pickerItems) { _, newItems in
                handlePickedPhotos(newItems)
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker(onCaptured: handleCaptured(image:), onError: { message in
                    cameraErrorText = message
                })
                .ignoresSafeArea()
            }
            .alert("Couldn't take photo",
                   isPresented: Binding(
                       get: { cameraErrorText != nil },
                       set: { if !$0 { cameraErrorText = nil } }
                   )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(cameraErrorText ?? "")
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Sections

    private var detailsSection: some View {
        Section("Details") {
            TextField("Yarn name (e.g. Malabrigo Ríos)", text: $name)

            TextField("Brand (optional, e.g. Brooklyn Tweed)", text: $brand)

            Picker("Weight", selection: $weight) {
                ForEach(YarnWeight.allCases) { weight in
                    Text(weight.rawValue).tag(weight)
                }
            }

            if weight == .custom {
                TextField("Describe the weight (e.g. 8-ply)", text: $customWeight)
            }

            TextField("Fiber (e.g. 100% Merino)", text: $fiber)

            TextField("Dye lot (optional, e.g. 2019-07)", text: $dyeLot)
                .autocorrectionDisabled()

            TextField("Storage location (optional, e.g. Box 2 — closet shelf)", text: $location)

            TextField("Care (optional, e.g. Hand wash, dry flat)", text: $careText)

            Picker("Collection", selection: $collectionChoice) {
                Text("No collection").tag(String?.none)
                ForEach(store.collectionNames, id: \.self) { name in
                    Text(name).tag(String?.some(name))
                }
                Text("New collection…").tag(String?.some(Self.newCollectionSentinel))
            }

            if collectionChoice == Self.newCollectionSentinel {
                TextField("Collection name (e.g. Sock yarn)", text: $newCollectionName)
                    .autocorrectionDisabled()
            }

            Toggle(isOn: $isLeftover) {
                Text("This is a leftover or partial skein")
            }
        }
    }

    /// The tag that reveals the "new collection" text field.
    private static let newCollectionSentinel = "__new__"

    /// Currency symbols offered with the price paid.
    private static let currencySymbols = ["$", "€", "£", "¥", "₹", "kr"]

    private var priceSection: some View {
        Section {
            HStack(spacing: 8) {
                TextField("Price paid (optional)", text: $priceText)
                    .keyboardType(.decimalPad)
                Spacer(minLength: 8)
                Picker("Currency", selection: $currencySymbol) {
                    ForEach(Self.currencySymbols, id: \.self) { symbol in
                        Text(symbol).tag(symbol)
                    }
                }
                .pickerStyle(.menu)
            }
        } header: {
            Text("Price paid")
        } footer: {
            Text("What you paid for this entry. The Insights dashboard scales it by how much remains to estimate the stash's total value.")
        }
    }

    private var colorSection: some View {
        Section("Color") {
            let selected = YarnColorPreset.preset(named: colorPresetName)
            HStack(spacing: 10) {
                Circle()
                    .fill(selected?.color ?? Theme.teal)
                    .frame(width: 28, height: 28)
                Text("\(colorPresetName) · \(selected?.family ?? "Other")")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                ForEach(YarnColorPreset.all) { preset in
                    Button {
                        colorPresetName = preset.name
                    } label: {
                        ZStack {
                            Circle()
                                .fill(preset.color)
                                .frame(width: 40, height: 40)
                            if colorPresetName == preset.name {
                                Circle()
                                    .strokeBorder(Theme.teal, lineWidth: 2.5)
                                    .frame(width: 46, height: 46)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var amountSection: some View {
        Section {
            HStack {
                Text("Remaining")
                Spacer()
                TextField("0", text: $amountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
            }
            Picker("Unit", selection: $unit) {
                ForEach(AmountUnit.allCases) { unit in
                    Text(unit.rawValue).tag(unit)
                }
            }
            .pickerStyle(.segmented)
        } footer: {
            Text("Approximate is fine — enter what you believe is left. These figures are user-entered estimates and aren't measured by the app.")
        }
    }

    private var lowReminderSection: some View {
        Section {
            Picker("Remind me below", selection: $lowThresholdPct) {
                Text("App default (\(Int(store.defaultLowThresholdPct))%)").tag(Double?.none)
                ForEach(StashStore.lowThresholdChoices, id: \.self) { pct in
                    Text("\(Int(pct))% of a full skein").tag(Double?.some(pct))
                }
            }
        } header: {
            Text("Low-yarn reminder")
        } footer: {
            let threshold = lowThresholdPct ?? store.defaultLowThresholdPct
            let full = unit.family == .weight
                ? unit.convert(100, to: unit)
                : unit.convert(weight.metersPer100g, to: unit)
            let value = full * threshold / 100
            Text("A full skein is ≈ \(YarnEntry.formatAmount(full)) \(unit.rawValue), so this reminds you at ≈ \(YarnEntry.formatAmount(value)) \(unit.rawValue). Reminders fire once per skein until it's refilled, and appear in the bell list on the Stash home.")
        }
    }

    private var photosSection: some View {
        Section("Photos") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
                ForEach(photoFiles, id: \.self) { file in
                    PhotoThumb(store: store, fileName: file)
                        .frame(height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                removePhoto(file)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.body)
                                    .foregroundStyle(.white, .black.opacity(0.55))
                            }
                            .padding(4)
                        }
                }

                PhotosPicker(selection: $pickerItems, maxSelectionCount: 6, matching: .images) {
                    VStack(spacing: 4) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.title3)
                        Text("Add")
                            .font(.caption2.weight(.medium))
                    }
                    .foregroundStyle(Theme.teal)
                    .frame(height: 72)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Theme.tealSoft)
                    )
                }

                Button {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        showCamera = true
                    } else {
                        cameraErrorText = "The camera isn't available on this device."
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "camera")
                            .font(.title3)
                        Text("Take")
                            .font(.caption2.weight(.medium))
                    }
                    .foregroundStyle(Theme.teal)
                    .frame(height: 72)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Theme.tealSoft)
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
        }
    }

    private var notesSection: some View {
        Section("Notes") {
            TextField("Dye lot, source, anything worth remembering", text: $notes, axis: .vertical)
                .lineLimit(2...5)
        }
    }

    // MARK: Actions

    private func populate() {
        guard !loadedExisting, let entry = existing else {
            loadedExisting = true
            return
        }
        name = entry.name
        brand = entry.brand ?? ""
        weight = entry.weight
        customWeight = entry.customWeight
        fiber = entry.fiber
        dyeLot = entry.dyeLot ?? ""
        colorPresetName = entry.colorName
        amountText = YarnEntry.formatAmount(entry.amount)
        unit = entry.unit
        isLeftover = entry.isLeftover
        notes = entry.notes
        lowThresholdPct = entry.lowThresholdPct
        collectionChoice = entry.collectionName
        newCollectionName = ""
        location = entry.location ?? ""
        careText = entry.careInstructions ?? ""
        if let price = entry.pricePaid {
            priceText = String(format: "%.2f", price)
        } else {
            priceText = ""
        }
        currencySymbol = entry.currencySymbol ?? "$"
        photoFiles = entry.photoFiles
        loadedExisting = true
    }

    private func handlePickedPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        Task {
            var newFiles: [String] = []
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let file = store.savePhotoData(data) {
                    newFiles.append(file)
                }
            }
            photoFiles.append(contentsOf: newFiles)
            pickerItems = []
        }
    }

    /// Runs a camera capture through the same downscale-and-store pipeline as
    /// library photos: encode, then hand the data to the store's photo saver.
    private func handleCaptured(image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.9) else {
            cameraErrorText = "The photo couldn't be saved."
            return
        }
        if let file = store.savePhotoData(data) {
            photoFiles.append(file)
        } else {
            cameraErrorText = "The photo couldn't be saved."
        }
    }

    private func removePhoto(_ file: String) {
        photoFiles.removeAll { $0 == file }
        removedPhotoFiles.append(file)
    }

    private func save() {
        guard let amount = amountValue else { return }
        var entry = existing ?? YarnEntry()
        entry.name = name.trimmingCharacters(in: .whitespaces)
        let trimmedBrand = brand.trimmingCharacters(in: .whitespaces)
        entry.brand = trimmedBrand.isEmpty ? nil : trimmedBrand
        entry.weight = weight
        entry.customWeight = customWeight
        entry.fiber = fiber.trimmingCharacters(in: .whitespaces)
        let trimmedLot = dyeLot.trimmingCharacters(in: .whitespaces)
        entry.dyeLot = trimmedLot.isEmpty ? nil : trimmedLot
        entry.colorName = colorPresetName
        entry.amount = amount
        entry.unit = unit
        entry.isLeftover = isLeftover
        entry.notes = notes
        entry.lowThresholdPct = lowThresholdPct
        let trimmedNew = newCollectionName.trimmingCharacters(in: .whitespaces)
        entry.collectionName = collectionChoice == Self.newCollectionSentinel
            ? (trimmedNew.isEmpty ? nil : trimmedNew)
            : collectionChoice
        let trimmedLocation = location.trimmingCharacters(in: .whitespaces)
        entry.location = trimmedLocation.isEmpty ? nil : trimmedLocation
        let trimmedCare = careText.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.careInstructions = trimmedCare.isEmpty ? nil : trimmedCare
        let trimmedPrice = priceText.trimmingCharacters(in: .whitespaces)
        if let value = Double(trimmedPrice.replacingOccurrences(of: ",", with: ".")), value >= 0 {
            entry.pricePaid = value
            entry.currencySymbol = currencySymbol
        } else {
            entry.pricePaid = nil
            entry.currencySymbol = nil
        }
        entry.photoFiles = photoFiles

        if isUnstoredDraft {
            store.add(entry)
        } else {
            removedPhotoFiles.forEach { store.deletePhotoFile($0) }
            store.update(entry)
        }
        dismiss()
    }
}

#Preview {
    YarnEditView(store: StashStore(), existing: nil)
}