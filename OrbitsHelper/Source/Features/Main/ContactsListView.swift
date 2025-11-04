import SwiftUI
import OrbitsKit

struct ContactsListView: View {
    @StateObject private var viewModel = ContactsListViewModel()
    @State private var editingPersonId: UUID?
    @State private var tagInputText = ""
    @State private var showingTagFilters = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Toolbar with search and filters
            VStack(spacing: 0) {
                // Search bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search contacts...", text: $viewModel.searchText)
                        .textFieldStyle(.plain)
                    
                    Spacer()
                    
                    // Tag filter button
                    Button(action: { showingTagFilters.toggle() }) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .foregroundColor(viewModel.selectedTagFilters.isEmpty ? .secondary : .blue)
                    }
                    .buttonStyle(.plain)
                    
                    // Select all / Deselect all
                    if viewModel.selectedContactIds.isEmpty {
                        Button("Select All") {
                            viewModel.selectAllContacts()
                        }
                        .buttonStyle(.plain)
                        .font(.caption)
                    } else {
                        Button("Deselect All (\(viewModel.selectedContactIds.count))") {
                            viewModel.deselectAllContacts()
                        }
                        .buttonStyle(.plain)
                        .font(.caption)
                    }
                }
                .padding()
                .background(Color(NSColor.controlBackgroundColor))
                
                // Tag filters bar
                if showingTagFilters {
                    Divider()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.allTags) { tag in
                                Button(action: {
                                    viewModel.toggleTagFilter(tag.id)
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: viewModel.selectedTagFilters.contains(tag.id) ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 12))
                                        Text(tag.label)
                                            .font(.caption)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(viewModel.selectedTagFilters.contains(tag.id) ? Color.blue.opacity(0.2) : Color.gray.opacity(0.1))
                                    .foregroundColor(viewModel.selectedTagFilters.contains(tag.id) ? .blue : .primary)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                            
                            if !viewModel.selectedTagFilters.isEmpty {
                                Button("Clear Filters") {
                                    viewModel.clearTagFilters()
                                }
                                .font(.caption)
                                .foregroundColor(.red)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                    }
                }
                
                // Bulk tag bar
                if !viewModel.selectedContactIds.isEmpty {
                    Divider()
                    BulkTagBarView(
                        selectedCount: viewModel.selectedContactIds.count,
                        allTags: viewModel.allTags,
                        onAddTag: { tagId in
                            Task {
                                await viewModel.bulkAddTag(tagId)
                            }
                        },
                        onDeselectAll: {
                            viewModel.deselectAllContacts()
                        }
                    )
                }
            }
            
            Divider()
            
            // Content
            if viewModel.isLoading {
                Spacer()
                ProgressView("Loading contacts...")
                Spacer()
            } else if let error = viewModel.errorMessage {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 40))
                        .foregroundColor(.orange)
                    Text("Error")
                        .font(.headline)
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Retry") {
                        Task {
                            await viewModel.loadData()
                        }
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
                Spacer()
            } else if viewModel.filteredContacts.isEmpty {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: viewModel.searchText.isEmpty ? "person.2" : "magnifyingglass")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                    Text(viewModel.searchText.isEmpty ? "No Contacts" : "No Results")
                        .font(.headline)
                    Text(viewModel.searchText.isEmpty ? "Sync your contacts to get started" : "Try a different search term")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                Spacer()
            } else {
                List(viewModel.filteredContacts) { person in
                    ContactRowView(
                        person: person,
                        tags: viewModel.tagsForPerson(person.id),
                        allTags: viewModel.allTags,
                        isSelected: viewModel.selectedContactIds.contains(person.id),
                        isEditing: editingPersonId == person.id,
                        tagInputText: tagInputText,
                        onToggleSelection: {
                            viewModel.toggleContactSelection(person.id)
                        },
                        onAddTag: {
                            if editingPersonId == person.id {
                                editingPersonId = nil
                                tagInputText = ""
                            } else {
                                editingPersonId = person.id
                                tagInputText = ""
                            }
                        },
                        onTagInputChanged: { text in
                            tagInputText = text
                        },
                        onTagSelected: { tag in
                            Task {
                                await viewModel.addTagToPerson(tag.id, personId: person.id)
                                tagInputText = ""
                            }
                        },
                        onCreateTag: { label in
                            Task {
                                do {
                                    let newTag = try await viewModel.createTag(label: label)
                                    await viewModel.addTagToPerson(newTag.id, personId: person.id)
                                    tagInputText = ""
                                } catch {
                                    // Handle error
                                }
                            }
                        },
                        onRemoveTag: { tag in
                            Task {
                                await viewModel.removeTagFromPerson(tag.id, personId: person.id)
                            }
                        }
                    )
                }
            }
        }
        .frame(minWidth: 600, minHeight: 500)
        .task {
            await viewModel.loadData()
        }
    }
}

struct BulkTagBarView: View {
    let selectedCount: Int
    let allTags: [Tag]
    let onAddTag: (UUID) -> Void
    let onDeselectAll: () -> Void
    
    @State private var showingTagPicker = false
    
    var body: some View {
        HStack {
            Text("\(selectedCount) contact\(selectedCount == 1 ? "" : "s") selected")
                .font(.caption)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Button(action: { showingTagPicker = true }) {
                HStack(spacing: 4) {
                    Image(systemName: "tag.fill")
                    Text("Add Tag")
                }
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.blue)
                .foregroundColor(.white)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showingTagPicker) {
                TagPickerPopoverView(
                    allTags: allTags,
                    onTagSelected: { tagId in
                        onAddTag(tagId)
                        showingTagPicker = false
                    }
                )
                .frame(width: 250, height: 300)
            }
            
            Button("Cancel") {
                onDeselectAll()
            }
            .buttonStyle(.plain)
            .font(.caption)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(NSColor.controlBackgroundColor))
    }
}

struct TagPickerPopoverView: View {
    let allTags: [Tag]
    let onTagSelected: (UUID) -> Void
    
    @State private var searchText = ""
    
    var filteredTags: [Tag] {
        guard !searchText.isEmpty else { return allTags }
        return allTags.filter { $0.label.localizedCaseInsensitiveContains(searchText) }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Search
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search tags...", text: $searchText)
                    .textFieldStyle(.plain)
            }
            .padding()
            
            Divider()
            
            // Tags list
            List(filteredTags) { tag in
                Button(action: {
                    onTagSelected(tag.id)
                }) {
                    Text(tag.label)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct ContactRowView: View {
    let person: Person
    let tags: [Tag]
    let allTags: [Tag]
    let isSelected: Bool
    let isEditing: Bool
    let tagInputText: String
    let onToggleSelection: () -> Void
    let onAddTag: () -> Void
    let onTagInputChanged: (String) -> Void
    let onTagSelected: (Tag) -> Void
    let onCreateTag: (String) -> Void
    let onRemoveTag: (Tag) -> Void
    
    @FocusState private var isTagInputFocused: Bool
    @State private var selectedSuggestionIndex: Int? = nil
    
    var filteredTags: [Tag] {
        guard !tagInputText.isEmpty else { return [] }
        let trimmedInput = tagInputText.trimmingCharacters(in: .whitespaces).lowercased()
        
        let matchingTags = allTags.filter { tag in
            tag.label.localizedCaseInsensitiveContains(trimmedInput) &&
            !tags.contains(where: { $0.id == tag.id })
        }
        
        // Sort: tags that start with input come first, then alphabetical
        return matchingTags.sorted { tag1, tag2 in
            let label1 = tag1.label.lowercased()
            let label2 = tag2.label.lowercased()
            
            let startsWith1 = label1.hasPrefix(trimmedInput)
            let startsWith2 = label2.hasPrefix(trimmedInput)
            
            // If one starts with input and the other doesn't, prioritize the one that starts with it
            if startsWith1 && !startsWith2 {
                return true
            } else if !startsWith1 && startsWith2 {
                return false
            }
            
            // If both start with input or both don't, sort alphabetically
            return label1 < label2
        }
    }
    
    var canCreateTag: Bool {
        let trimmed = tagInputText.trimmingCharacters(in: .whitespaces)
        return !trimmed.isEmpty && filteredTags.isEmpty
    }
    
    var selectedTag: Tag? {
        guard let index = selectedSuggestionIndex,
              index >= 0,
              index < filteredTags.count else {
            return filteredTags.first
        }
        return filteredTags[index]
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                // Selection checkbox
                Button(action: onToggleSelection) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(isSelected ? .blue : .secondary)
                        .font(.system(size: 20))
                }
                .buttonStyle(.plain)
                
                // Avatar/Initials
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.2))
                        .frame(width: 40, height: 40)
                    
                    Text(initials)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.blue)
                }
                
                // Name and last message
                VStack(alignment: .leading, spacing: 4) {
                    Text(person.displayName ?? person.contactIdentifier)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)
                    
                    // Last message info
                    if let lastMessageDate = person.lastMessageAt {
                        Text(formatDate(lastMessageDate))
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Add tag button
                Button(action: onAddTag) {
                    Image(systemName: isEditing ? "xmark.circle.fill" : "plus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
            }
            
            // Tags display and input inline
            HStack(spacing: 4) {
                // Existing tags
                ForEach(tags) { tag in
                    HStack(spacing: 4) {
                        Text(tag.label)
                            .font(.system(size: 11))
                        Button(action: { onRemoveTag(tag) }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10))
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.blue.opacity(0.15))
                    .foregroundColor(.blue)
                    .clipShape(Capsule())
                }
                
                // Tag input (when editing)
                if isEditing {
                    HStack(spacing: 4) {
                        TextField("Type tag name...", text: Binding(
                            get: { tagInputText },
                            set: { newValue in
                                onTagInputChanged(newValue)
                                // Reset selection when text changes
                                selectedSuggestionIndex = nil
                            }
                        ))
                        .textFieldStyle(.plain)
                        .focused($isTagInputFocused)
                        .frame(width: 150)
                        .onKeyPress(.return) {
                            let trimmedText = tagInputText.trimmingCharacters(in: .whitespaces)
                            guard !trimmedText.isEmpty else { return .ignored }
                            
                            // If there's a selected or matching tag, select it
                            if let tagToSelect = selectedTag {
                                onTagSelected(tagToSelect)
                            } else if canCreateTag {
                                // Otherwise, create a new tag
                                onCreateTag(trimmedText)
                            }
                            return .handled
                        }
                        .onKeyPress(.upArrow) {
                            if !filteredTags.isEmpty {
                                if let currentIndex = selectedSuggestionIndex {
                                    selectedSuggestionIndex = max(0, currentIndex - 1)
                                } else {
                                    selectedSuggestionIndex = filteredTags.count - 1
                                }
                                return .handled
                            }
                            return .ignored
                        }
                        .onKeyPress(.downArrow) {
                            if !filteredTags.isEmpty {
                                if let currentIndex = selectedSuggestionIndex {
                                    selectedSuggestionIndex = min(filteredTags.count - 1, currentIndex + 1)
                                } else {
                                    selectedSuggestionIndex = 0
                                }
                                return .handled
                            }
                            return .ignored
                        }
                        
                        // Tag suggestions inline
                        if !filteredTags.isEmpty {
                            ForEach(Array(filteredTags.prefix(3).enumerated()), id: \.element.id) { index, tag in
                                let isSelected = selectedSuggestionIndex == index || 
                                               (selectedSuggestionIndex == nil && index == 0)
                                Button(action: {
                                    onTagSelected(tag)
                                }) {
                                    Text(tag.label)
                                        .font(.caption)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(isSelected ? Color.blue.opacity(0.3) : Color.gray.opacity(0.2))
                                        .foregroundColor(isSelected ? .blue : .primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        
                        // Create tag button inline - only show when no matches
                        if canCreateTag {
                            let isSelected = selectedSuggestionIndex == nil && filteredTags.isEmpty
                            Button(action: {
                                onCreateTag(tagInputText.trimmingCharacters(in: .whitespaces))
                            }) {
                                HStack(spacing: 2) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 10))
                                    Text(tagInputText.trimmingCharacters(in: .whitespaces))
                                        .font(.caption)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(isSelected ? Color.green.opacity(0.4) : Color.green.opacity(0.2))
                                .foregroundColor(.green)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(Color(NSColor.controlBackgroundColor))
                    .clipShape(Capsule())
                    .onAppear {
                        isTagInputFocused = true
                    }
                }
            }
        }
        .padding(.vertical, 8)
    }
    
    private var initials: String {
        guard let displayName = person.displayName else { return "?" }
        let components = displayName.split(separator: " ")
        if components.count >= 2 {
            return String(components[0].prefix(1)).uppercased() + String(components[1].prefix(1)).uppercased()
        } else if let first = components.first {
            return String(first.prefix(2)).uppercased()
        }
        return "?"
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

