import PhotosUI
import SwiftUI
import TallyCore

struct ReceiptsView: View {
    @Environment(ReceiptLibrary.self) private var library
    @State private var model = ReceiptsViewModel()
    @State private var picked: PhotosPickerItem?
    @State private var showPaste = false

    var body: some View {
        NavigationStack {
            Group {
                if library.receipts.isEmpty { emptyState } else { list }
            }
            .navigationTitle("Receipts")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { menu }
                ToolbarItem(placement: .topBarTrailing) {
                    PhotosPicker(selection: $picked, matching: .images) {
                        Label("Scan", systemImage: "camera.viewfinder")
                    }
                }
            }
            .overlay {
                if model.isBusy {
                    ProgressView("Reading receipt…").padding().background(.regularMaterial, in: .rect(cornerRadius: 12))
                }
            }
            .onChange(of: picked) { _, item in Task { await load(item) } }
            .task {
                if let path = Launch.scanFile, let data = FileManager.default.contents(atPath: path) {
                    await model.read(imageData: data)
                }
            }
            .sheet(item: $model.draft) { draft in
                ReviewView(receipt: draft.receipt) { saved in
                    library.add([saved])
                    model.dismissDraft()
                }
            }
            .sheet(isPresented: $showPaste) { PasteView { text in Task { await model.read(text: text) } } }
            .alert("Couldn't read the receipt", isPresented: .constant(model.failure != nil)) {
                Button("OK", action: model.dismissFailure)
            } message: {
                Text(model.failure ?? "")
            }
        }
    }

    private var list: some View {
        List {
            ForEach(library.receipts) { receipt in
                NavigationLink { ReceiptDetail(receipt: receipt) } label: { ReceiptRow(receipt: receipt) }
            }
            .onDelete { offsets in library.delete(ids: Set(offsets.map { library.receipts[$0].id })) }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No receipts yet", systemImage: "doc.text.viewfinder")
        } description: {
            Text("Scan a receipt photo, paste receipt text, or load sample data to explore.")
        } actions: {
            Button("Load sample data", action: loadSamples).buttonStyle(.borderedProminent)
        }
    }

    private var menu: some View {
        Menu {
            Button("Paste receipt text", systemImage: "doc.on.clipboard") { showPaste = true }
            Button("Load sample data", systemImage: "square.and.arrow.down", action: loadSamples)
            Button("Delete all", systemImage: "trash", role: .destructive, action: library.deleteAll)
        } label: { Label("More", systemImage: "ellipsis.circle") }
    }

    private func loadSamples() {
        library.add(SampleData.receipts())
    }

    private func load(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return }
        picked = nil
        await model.read(imageData: data)
    }
}
