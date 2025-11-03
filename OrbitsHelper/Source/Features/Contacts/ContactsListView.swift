import SwiftUI
import OrbitsKit
#if os(macOS)
import AppKit
#endif

struct ContactsListView: View {
    @StateObject private var viewModel = AllContactsViewModel()
    @StateObject private var syncViewModel = SyncViewModel()
    @State private var searchText = ""
    @State private var showingFilterMenu = false
    @State private var showingTagPicker = false
    @State private var selectedPerson: Person?
    @State private var tagCategories: [TagCategory] = []
    private let supabaseService = SupabaseService(client: SupabaseManager.shared.client)
    
    private var filteredContacts: [Person] {
        let contacts = viewModel.filteredAndSortedContacts
        
        guard !searchText.isEmpty else { return contacts }
        
        return contacts.filter { person in
            // Search in display name
            if let displayName = person.displayName,
               displayName.localizedCaseInsensitiveContains(searchText) {
                return true
            }
            
            // Search in contact identifier
            if person.contactIdentifier.localizedCaseInsensitiveContains(searchText) {
                return true
            }
            
            // Search in phone number
            if let phoneNumber = person.phoneNumber,
               phoneNumber.localizedCaseInsensitiveContains(searchText) {
                return true
            }
            
            // Search in email
            if let email = person.emailAddress,
               email.localizedCaseInsensitiveContains(searchText) {
                return true
            }
            
            return false
        }
    }
    
    private var hasActiveFilters: Bool {
        !viewModel.selectedTagIds.isEmpty
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if viewModel.isLoading {
                    ProgressView("Loading contacts...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = viewModel.errorMessage {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 50))
                            .foregroundColor(.orange)
                        Text("Error")
                            .font(.headline)
                        Text(error)
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                        Button("Try Again") {
                            Task {
                                await viewModel.loadData()
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredContacts.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: searchText.isEmpty && !hasActiveFilters ? "person.2" : "magnifyingglass")
                            .font(.system(size: 50))
                            .foregroundColor(.secondary)
                        Text(searchText.isEmpty && !hasActiveFilters ? "No Contacts" : "No Results")
                            .font(.headline)
                        Text(searchText.isEmpty && !hasActiveFilters ? "Add some contacts to get started" : "Try a different search term or adjust filters")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(filteredContacts) { person in
                            ContactCard(
                                person: person,
                                tags: viewModel.tagsForPerson(person.id),
                                onTap: {
                                    // Could navigate to detail view if needed
                                },
                                onMessage: {
                                    openMessagesApp(for: person)
                                },
                                onAddTag: {
                                    selectedPerson = person
                                    showingTagPicker = true
                                }
                            )
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        }
                    }
                    .listStyle(PlainListStyle())
                }
            }
            .navigationTitle("Contacts")
            .searchable(text: $searchText, prompt: "Search contacts")
            .refreshable {
                await viewModel.loadData()
            }
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    HStack(spacing: 16) {
                        // Sync button - syncs from Mac to Supabase
                        Button(action: {
                            Task {
                                await syncViewModel.triggerSync()
                                // Reload contacts after sync to show updated data
                                await viewModel.loadData()
                            }
                        }) {
                            if syncViewModel.isSyncing {
                                ProgressView()
                                    .scaleEffect(0.7)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .foregroundColor(.blue)
                            }
                        }
                        .help("Sync contacts and messages from Mac")
                        .disabled(syncViewModel.isSyncing)
                        
                        // Refresh button - pulls latest data from Supabase
                        Button(action: {
                            Task {
                                await viewModel.loadData()
                            }
                        }) {
                            Image(systemName: "arrow.clockwise.circle")
                                .foregroundColor(.blue)
                        }
                        .help("Refresh contacts from server")
                        .disabled(viewModel.isLoading)
                        
                        // Filter button
                        Button(action: { showingFilterMenu = true }) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                                .foregroundColor(hasActiveFilters ? .blue : .gray)
                        }
                        .help("Filter by tags")
                    }
                }
            }
            .refreshable {
                await viewModel.loadData()
            }
            .sheet(isPresented: $showingFilterMenu) {
                ContactsFilterView(viewModel: viewModel)
            }
            .sheet(isPresented: $showingTagPicker) {
                if let person = selectedPerson {
                    tagPickerSheet(for: person)
                }
            }
            .task {
                await loadInitialData()
            }
        }
        .frame(minWidth: 800, minHeight: 600)
    }
    
    private func loadInitialData() async {
        await viewModel.loadData()
        await loadTagCategories()
    }
    
    private func loadTagCategories() async {
        do {
            tagCategories = try await supabaseService.fetchTagCategories()
        } catch {
            print("Failed to load tag categories: \(error)")
        }
    }
    
    @ViewBuilder
    private func tagPickerSheet(for person: Person) -> some View {
        let currentTags = viewModel.tagsForPerson(person.id)
        
        TagPickerView(
            allTags: viewModel.allTags,
            categories: tagCategories,
            selectedTags: currentTags,
            supabaseService: supabaseService,
            onSave: { selectedTags in
                Task {
                    await updatePersonTags(person: person, selectedTags: selectedTags)
                }
            },
            onCancel: {
                showingTagPicker = false
                selectedPerson = nil
            }
        )
        .onAppear {
            // Ensure tags and categories are loaded when picker opens
            Task {
                if viewModel.allTags.isEmpty {
                    await viewModel.loadData()
                }
                if tagCategories.isEmpty {
                    await loadTagCategories()
                }
            }
        }
    }
    
    private func updatePersonTags(person: Person, selectedTags: [Tag]) async {
        let currentTagIds = Set(viewModel.tagsForPerson(person.id).map { $0.id })
        let newTagIds = Set(selectedTags.map { $0.id })
        
        // Tags to add
        let tagsToAdd = newTagIds.subtracting(currentTagIds)
        for tagId in tagsToAdd {
            do {
                try await supabaseService.addTagToPerson(tagId, personId: person.id)
            } catch {
                print("Failed to add tag: \(error)")
            }
        }
        
        // Tags to remove
        let tagsToRemove = currentTagIds.subtracting(newTagIds)
        for tagId in tagsToRemove {
            do {
                try await supabaseService.removeTagFromPerson(tagId, personId: person.id)
            } catch {
                print("Failed to remove tag: \(error)")
            }
        }
        
        // Reload data to reflect changes
        await viewModel.loadData()
        showingTagPicker = false
        selectedPerson = nil
    }
    
    private func openMessagesApp(for person: Person) {
        let contactIdentifier = person.phoneNumber ?? person.emailAddress ?? person.contactIdentifier
        
        // Clean phone number (remove non-numeric characters except +)
        let cleanedIdentifier = contactIdentifier.replacingOccurrences(of: "[^0-9+]", with: "", options: .regularExpression)
        
        if let url = URL(string: "sms:\(cleanedIdentifier)") {
            NSWorkspace.shared.open(url)
        }
    }
}

