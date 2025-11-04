import Foundation
import OrbitsKit

@MainActor
final class ContactsListViewModel: ObservableObject {
    @Published var contacts: [Person] = []
    @Published var allTags: [Tag] = []
    @Published var personTagsMap: [UUID: [Tag]] = [:]
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var searchText = ""
    @Published var selectedContactIds: Set<UUID> = []
    @Published var selectedTagFilters: Set<UUID> = []
    
    private let supabaseService: SupabaseService
    
    init() {
        self.supabaseService = SupabaseService(client: SupabaseManager.shared.client)
    }
    
    var filteredContacts: [Person] {
        var filtered = contacts
        
        // Filter by search text
        if !searchText.isEmpty {
            filtered = filtered.filter { person in
                let name = person.displayName ?? person.contactIdentifier
                if name.localizedCaseInsensitiveContains(searchText) {
                    return true
                }
                
                // Also search in tags
                if let tags = personTagsMap[person.id] {
                    for tag in tags {
                        if tag.label.localizedCaseInsensitiveContains(searchText) {
                            return true
                        }
                    }
                }
                
                return false
            }
        }
        
        // Filter by selected tags (show contacts that have at least one of the selected tags)
        if !selectedTagFilters.isEmpty {
            filtered = filtered.filter { person in
                let personTagIds = Set((personTagsMap[person.id] ?? []).map { $0.id })
                return !personTagIds.isDisjoint(with: selectedTagFilters)
            }
        }
        
        return filtered
    }
    
    func loadData() async {
        isLoading = true
        errorMessage = nil
        
        do {
            async let contactsTask = supabaseService.fetchPersons()
            async let tagsTask = supabaseService.fetchTags()
            async let personTagsTask = supabaseService.fetchAllPersonTags()
            
            let (fetchedContacts, fetchedTags, fetchedPersonTags) = try await (
                contactsTask, tagsTask, personTagsTask
            )
            
            contacts = fetchedContacts.sorted { person1, person2 in
                // Sort by most recent message first
                let date1 = person1.lastMessageAt ?? Date.distantPast
                let date2 = person2.lastMessageAt ?? Date.distantPast
                
                // Most recent first (descending)
                if date1 > date2 {
                    return true
                } else if date1 < date2 {
                    return false
                } else {
                    // If dates are equal (or both nil), sort alphabetically by name
                    let name1 = person1.displayName ?? person1.contactIdentifier
                    let name2 = person2.displayName ?? person2.contactIdentifier
                    return name1.localizedCaseInsensitiveCompare(name2) == .orderedAscending
                }
            }
            
            allTags = fetchedTags.sorted { $0.label < $1.label }
            
            // Build person tags map
            var tagMap: [UUID: [Tag]] = [:]
            for personTag in fetchedPersonTags {
                if let tag = fetchedTags.first(where: { $0.id == personTag.tagId }) {
                    if tagMap[personTag.personId] == nil {
                        tagMap[personTag.personId] = []
                    }
                    tagMap[personTag.personId]?.append(tag)
                }
            }
            personTagsMap = tagMap
            
        } catch {
            errorMessage = "Failed to load data: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func tagsForPerson(_ personId: UUID) -> [Tag] {
        return personTagsMap[personId] ?? []
    }
    
    func addTagToPerson(_ tagId: UUID, personId: UUID) async {
        // Check if tag already exists on this person
        let existingTags = personTagsMap[personId] ?? []
        if existingTags.contains(where: { $0.id == tagId }) {
            return // Tag already exists, skip
        }
        
        do {
            try await supabaseService.addTagToPerson(tagId, personId: personId)
            
            // Update local state
            if let tag = allTags.first(where: { $0.id == tagId }) {
                if personTagsMap[personId] == nil {
                    personTagsMap[personId] = []
                }
                if !personTagsMap[personId]!.contains(where: { $0.id == tagId }) {
                    personTagsMap[personId]?.append(tag)
                }
            }
        } catch {
            errorMessage = "Failed to add tag: \(error.localizedDescription)"
        }
    }
    
    func removeTagFromPerson(_ tagId: UUID, personId: UUID) async {
        do {
            try await supabaseService.removeTagFromPerson(tagId, personId: personId)
            
            // Update local state
            personTagsMap[personId]?.removeAll { $0.id == tagId }
        } catch {
            errorMessage = "Failed to remove tag: \(error.localizedDescription)"
        }
    }
    
    func createTag(label: String) async throws -> Tag {
        guard let userId = SupabaseManager.shared.client.auth.currentSession?.user.id else {
            throw NSError(domain: "ContactsListViewModel", code: 1, userInfo: [NSLocalizedDescriptionKey: "Not authenticated"])
        }
        
        let newTag = Tag(userId: userId, label: label)
        let createdTag = try await supabaseService.createTag(newTag)
        
        // Update local state
        allTags.append(createdTag)
        allTags.sort { $0.label < $1.label }
        
        return createdTag
    }
    
    // MARK: - Bulk Operations
    
    func toggleContactSelection(_ personId: UUID) {
        if selectedContactIds.contains(personId) {
            selectedContactIds.remove(personId)
        } else {
            selectedContactIds.insert(personId)
        }
    }
    
    func selectAllContacts() {
        selectedContactIds = Set(filteredContacts.map { $0.id })
    }
    
    func deselectAllContacts() {
        selectedContactIds.removeAll()
    }
    
    func bulkAddTag(_ tagId: UUID) async {
        guard !selectedContactIds.isEmpty else { return }
        
        errorMessage = nil
        
        // Add tag to all selected contacts (skip if tag already exists)
        for personId in selectedContactIds {
            // Check if tag already exists on this person
            let existingTags = personTagsMap[personId] ?? []
            if existingTags.contains(where: { $0.id == tagId }) {
                continue // Skip if tag already exists
            }
            
            do {
                try await supabaseService.addTagToPerson(tagId, personId: personId)
                
                // Update local state
                if let tag = allTags.first(where: { $0.id == tagId }) {
                    if personTagsMap[personId] == nil {
                        personTagsMap[personId] = []
                    }
                    if !personTagsMap[personId]!.contains(where: { $0.id == tagId }) {
                        personTagsMap[personId]?.append(tag)
                    }
                }
            } catch {
                errorMessage = "Failed to add tag to some contacts: \(error.localizedDescription)"
            }
        }
    }
    
    func bulkRemoveTag(_ tagId: UUID) async {
        guard !selectedContactIds.isEmpty else { return }
        
        errorMessage = nil
        
        // Remove tag from all selected contacts
        for personId in selectedContactIds {
            do {
                try await supabaseService.removeTagFromPerson(tagId, personId: personId)
                personTagsMap[personId]?.removeAll { $0.id == tagId }
            } catch {
                errorMessage = "Failed to remove tag from some contacts: \(error.localizedDescription)"
            }
        }
    }
    
    // MARK: - Tag Filtering
    
    func toggleTagFilter(_ tagId: UUID) {
        if selectedTagFilters.contains(tagId) {
            selectedTagFilters.remove(tagId)
        } else {
            selectedTagFilters.insert(tagId)
        }
    }
    
    func clearTagFilters() {
        selectedTagFilters.removeAll()
    }
}

