import SwiftUI
import OrbitsKit

struct TagPickerView: View {
    let person: Person
    let allTags: [Tag]
    let selectedTags: [Tag]
    let onSave: ([UUID]) -> Void
    let onCreateTag: (String) async -> UUID?
    
    @Environment(\.dismiss) var dismiss
    @State private var searchText = ""
    @State private var selectedTagIds: Set<UUID>
    @State private var isCreatingTag = false
    @State private var errorMessage: String?
    
    init(
        person: Person,
        allTags: [Tag],
        selectedTags: [Tag],
        onSave: @escaping ([UUID]) -> Void,
        onCreateTag: @escaping (String) async -> UUID?
    ) {
        self.person = person
        self.allTags = allTags
        self.selectedTags = selectedTags
        self.onSave = onSave
        self.onCreateTag = onCreateTag
        self._selectedTagIds = State(initialValue: Set(selectedTags.map { $0.id }))
    }
    
    var filteredTags: [Tag] {
        let tags = allTags
        
        if searchText.isEmpty {
            return tags
        }
        
        return tags.filter { tag in
            tag.label.localizedCaseInsensitiveContains(searchText)
        }
    }
    
    var hasExactMatch: Bool {
        guard !searchText.isEmpty else { return false }
        return allTags.contains { tag in
            tag.label.localizedCaseInsensitiveCompare(searchText.trimmingCharacters(in: .whitespaces)) == .orderedSame
        }
    }
    
    var canCreateTag: Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty && !hasExactMatch
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add Tags")
                        .font(.headline)
                    Text(person.displayName ?? person.contactIdentifier)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                
                Button("Save") {
                    onSave(Array(selectedTagIds))
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            
            Divider()
            
            // Search field
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search or create tag...", text: $searchText)
                        .textFieldStyle(.plain)
                        .onSubmit {
                            if canCreateTag {
                                createNewTag()
                            }
                        }
                }
                .padding(8)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(6)
                
                // Create tag button
                if canCreateTag {
                    Button(action: createNewTag) {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("Create tag: \"\(searchText.trimmingCharacters(in: .whitespaces))\"")
                        }
                        .font(.subheadline)
                        .foregroundColor(.blue)
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 4)
                }
                
                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.leading, 4)
                }
            }
            .padding()
            
            Divider()
            
            // Tags list
            if filteredTags.isEmpty && !canCreateTag {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "tag")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                    Text(searchText.isEmpty ? "No Tags" : "No Matching Tags")
                        .font(.headline)
                    Text(searchText.isEmpty ? "Create your first tag by typing above" : "Type to create a new tag")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                Spacer()
            } else {
                List {
                    ForEach(filteredTags) { tag in
                        TagRowView(
                            tag: tag,
                            isSelected: selectedTagIds.contains(tag.id),
                            onToggle: {
                                toggleTag(tag)
                            }
                        )
                    }
                }
            }
        }
        .frame(width: 400, height: 500)
    }
    
    private func toggleTag(_ tag: Tag) {
        if selectedTagIds.contains(tag.id) {
            selectedTagIds.remove(tag.id)
        } else {
            selectedTagIds.insert(tag.id)
        }
    }
    
    private func createNewTag() {
        let tagName = searchText.trimmingCharacters(in: .whitespaces)
        guard !tagName.isEmpty else { return }
        
        isCreatingTag = true
        errorMessage = nil
        
        Task {
            let newTagId = await onCreateTag(tagName)
            await MainActor.run {
                if let tagId = newTagId {
                    selectedTagIds.insert(tagId)
                    searchText = ""
                } else {
                    errorMessage = "Failed to create tag"
                }
                isCreatingTag = false
            }
        }
    }
}

struct TagRowView: View {
    let tag: Tag
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: onToggle) {
            HStack {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .blue : .secondary)
                
                Text(tag.label)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

