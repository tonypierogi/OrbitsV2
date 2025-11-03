import SwiftUI
import OrbitsKit
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct ContactCard: View {
    let person: Person
    let tags: [Tag]
    let onTap: () -> Void
    let onMessage: () -> Void
    let onAddTag: (() -> Void)?
    
    init(person: Person, tags: [Tag] = [], onTap: @escaping () -> Void, onMessage: @escaping () -> Void = {}, onAddTag: (() -> Void)? = nil) {
        self.person = person
        self.tags = tags
        self.onTap = onTap
        self.onMessage = onMessage
        self.onAddTag = onAddTag
    }
    
    private var daysSinceLastContact: Int? {
        guard let lastMessageDate = person.lastMessageDate else { return nil }
        return Calendar.current.dateComponents([.day], from: lastMessageDate, to: Date()).day
    }
    
    private var isOverdue: Bool {
        guard let orbit = person.orbit,
              let days = daysSinceLastContact else { return false }
        return days > orbit.intervalDays
    }
    
    private var daysOverdue: Int? {
        guard let orbit = person.orbit,
              let days = daysSinceLastContact else { return nil }
        let overdue = days - orbit.intervalDays
        return overdue > 0 ? overdue : nil
    }
    
    private var statusColor: Color {
        guard let orbit = person.orbit,
              let days = daysSinceLastContact else { return .gray }
        
        if days > orbit.intervalDays {
            return .red
        } else if days > orbit.intervalDays - orbit.slackDays {
            return .orange
        } else {
            return .green
        }
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Profile image or initials
            ZStack {
                Circle()
                    .fill(Color.gray.opacity(0.15))
                    .frame(width: 48, height: 48)
                
                Text(initials)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.primary)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                // Name
                Text(person.displayName ?? person.contactIdentifier)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                
                // Last message text
                if let lastMessageText = person.lastMessageText, !lastMessageText.isEmpty {
                    Text(lastMessageText)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                } else {
                    Text("No messages")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary.opacity(0.6))
                        .italic()
                }
                
                // Date and tags row
                HStack(spacing: 8) {
                    // Date
                    if let lastMessageDate = person.lastMessageAt {
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                            
                            Text(formatDate(lastMessageDate))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Tags
                    if !tags.isEmpty {
                        HStack(spacing: 4) {
                            ForEach(tags.prefix(2)) { tag in
                                Text(tag.label)
                                    .font(.system(size: 10))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.blue.opacity(0.1))
                                    .foregroundColor(.blue)
                                    .clipShape(Capsule())
                            }
                            
                            if tags.count > 2 {
                                Text("+\(tags.count - 2)")
                                    .font(.system(size: 10))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.gray.opacity(0.1))
                                    .foregroundColor(.gray)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
            }
            
            Spacer(minLength: 8)
            
            // Right side items
            HStack(spacing: 8) {
                // Add tag button (plus button)
                if let onAddTag = onAddTag {
                    Button(action: {
                        onAddTag()
                    }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.blue)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(BorderlessButtonStyle())
                    .help("Add tags")
                }
                
                // Message button
                Button(action: {
                    onMessage()
                }) {
                    Image(systemName: "message.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.blue)
                        .clipShape(Circle())
                }
                .buttonStyle(BorderlessButtonStyle()) // Prevents button from capturing the entire row tap
                
                // Status indicator
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
            }
        }
        .padding(16)
        .frame(minHeight: 80)
        .background(secondarySystemBackground)
        .cornerRadius(16)
        .contentShape(Rectangle())
    }
    
    private var secondarySystemBackground: Color {
        #if os(macOS)
        return Color(NSColor.controlBackgroundColor)
        #else
        return Color(UIColor.secondarySystemBackground)
        #endif
    }
    
    private var initials: String {
        guard let displayName = person.displayName else { return "?" }
        let components = displayName.split(separator: " ")
        if components.count >= 2 {
            return String(components[0].prefix(1)).uppercased() + String(components[1].prefix(1)).uppercased()
        } else if let first = components.first {
            return String(first.prefix(1)).uppercased()
        }
        return "?"
    }
    
    private func formatDate(_ date: Date) -> String {
        let calendar = Calendar.current
        let now = Date()
        
        if calendar.isDateInToday(date) {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            return formatter.string(from: date)
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else if calendar.dateComponents([.day], from: date, to: now).day ?? 0 < 7 {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEEE"
            return formatter.string(from: date)
        } else {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            return formatter.string(from: date)
        }
    }
}

struct ContactCard_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 16) {
            ContactCard(
                person: Person(
                    userId: UUID(),
                    contactIdentifier: "john@example.com",
                    displayName: "John Doe",
                    orbitId: UUID(),
                    unreadCount: 3,
                    lastMessageAt: Date().addingTimeInterval(-86400 * 15),
                    lastMessageText: "Hey, how are you doing?",
                    orbit: Orbit(
                        userId: UUID(),
                        name: "Near",
                        intervalDays: 14,
                        slackDays: 7,
                        position: 1
                    )
                ),
                onTap: {},
                onMessage: {}
            )
            
            ContactCard(
                person: Person(
                    userId: UUID(),
                    contactIdentifier: "jane@example.com",
                    displayName: "Jane Smith",
                    orbitId: UUID(),
                    lastMessageAt: Date().addingTimeInterval(-86400 * 5),
                    lastMessageText: "Thanks for the update!",
                    orbit: Orbit(
                        userId: UUID(),
                        name: "Near",
                        intervalDays: 14,
                        slackDays: 7,
                        position: 1
                    )
                ),
                onTap: {},
                onMessage: {}
            )
        }
        .padding()
    }
}