import SwiftUI
import OrbitsKit

struct ContactsFilterView: View {
    @ObservedObject var viewModel: AllContactsViewModel
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                // Tags section
                if !viewModel.allTags.isEmpty {
                    Section("Tags") {
                        ForEach(viewModel.allTags) { tag in
                            HStack {
                                Text(tag.label)
                                Spacer()
                                if viewModel.selectedTagIds.contains(tag.id) {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.toggleTagSelection(tag.id)
                            }
                        }
                    }
                } else {
                    Section {
                        Text("No tags available")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Filter Contacts")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Clear All") {
                        viewModel.clearFilters()
                    }
                    .disabled(viewModel.selectedTagIds.isEmpty)
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .frame(width: 400, height: 500)
    }
}

