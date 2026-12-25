import Foundation

public enum SlashCommandKind: String, CaseIterable, Hashable, Sendable {
    case ai
    case chat
    case vocab
    case learn
    case theme
    case usage
    case clip
    case shots
    case settings
}

public struct SlashCommandDefinition: Identifiable, Hashable, Sendable {
    public let id: String
    public let trigger: String
    public let title: String
    public let subtitle: String
    public let symbolName: String
    public let kind: SlashCommandKind
    public let expectsArgument: Bool

    public init(
        trigger: String,
        title: String,
        subtitle: String,
        symbolName: String,
        kind: SlashCommandKind,
        expectsArgument: Bool
    ) {
        self.id = "cmd:\(trigger)"
        self.trigger = trigger
        self.title = title
        self.subtitle = subtitle
        self.symbolName = symbolName
        self.kind = kind
        self.expectsArgument = expectsArgument
    }

    public static let all: [SlashCommandDefinition] = [
        SlashCommandDefinition(
            trigger: "/ai",
            title: "/ai",
            subtitle: "Ask AI a quick question inline",
            symbolName: "sparkles",
            kind: .ai,
            expectsArgument: true
        ),
        SlashCommandDefinition(
            trigger: "/chat",
            title: "/chat",
            subtitle: "Start an interactive AI chat session",
            symbolName: "bubble.left.and.bubble.right.fill",
            kind: .chat,
            expectsArgument: false
        ),
        SlashCommandDefinition(
            trigger: "/vocab",
            title: "/vocab",
            subtitle: "Look up word info or review progress in In My Life",
            symbolName: "character.book.closed.fill",
            kind: .vocab,
            expectsArgument: false
        ),
        SlashCommandDefinition(
            trigger: "/learn",
            title: "/learn",
            subtitle: "Add a word to Learning in In My Life",
            symbolName: "plus.circle.fill",
            kind: .learn,
            expectsArgument: true
        ),
        SlashCommandDefinition(
            trigger: "/theme",
            title: "/theme",
            subtitle: "Switch appearance theme live",
            symbolName: "paintpalette.fill",
            kind: .theme,
            expectsArgument: false
        ),
        SlashCommandDefinition(
            trigger: "/usage",
            title: "/usage",
            subtitle: "See Claude and Antigravity usage limits",
            symbolName: "gauge.with.dots.needle.33percent",
            kind: .usage,
            expectsArgument: false
        ),
        SlashCommandDefinition(
            trigger: "/clip",
            title: "/clip",
            subtitle: "Copy something again from your clipboard history",
            symbolName: "doc.on.clipboard.fill",
            kind: .clip,
            expectsArgument: false
        ),
        SlashCommandDefinition(
            trigger: "/shots",
            title: "/shots",
            subtitle: "Copy a recent screenshot",
            symbolName: "camera.viewfinder",
            kind: .shots,
            expectsArgument: false
        ),
        SlashCommandDefinition(
            trigger: "/settings",
            title: "/settings",
            subtitle: "Configure AI provider & API key (Keychain)",
            symbolName: "gearshape.fill",
            kind: .settings,
            expectsArgument: false
        )
    ]
}

public struct SlashCommandAction: Identifiable, Hashable, Sendable {
    public let id: String
    public let definition: SlashCommandDefinition
    public let argument: String
    public let isAutocompleteOnly: Bool

    public init(
        definition: SlashCommandDefinition,
        argument: String = "",
        isAutocompleteOnly: Bool = false
    ) {
        self.id = "cmdAction:\(definition.trigger):\(argument):\(isAutocompleteOnly)"
        self.definition = definition
        self.argument = argument
        self.isAutocompleteOnly = isAutocompleteOnly
    }
}

public enum SlashCommandParser: Sendable {
    /// Parses queries beginning with `/`. Returns `nil` for non-slash queries.
    public static func parse(_ rawInput: String) -> [SlashCommandAction]? {
        let trimmedStart = rawInput.drop(while: { $0.isWhitespace })
        guard trimmedStart.hasPrefix("/") else { return nil }

        let full = String(trimmedStart)
        let firstSpaceIdx = full.firstIndex(where: { $0.isWhitespace })

        if let spaceIdx = firstSpaceIdx {
            let cmdToken = String(full[..<spaceIdx]).lowercased()
            let arg = String(full[spaceIdx...]).trimmingCharacters(in: .whitespacesAndNewlines)

            if let exact = SlashCommandDefinition.all.first(where: { $0.trigger == cmdToken }) {
                return [
                    SlashCommandAction(
                        definition: exact,
                        argument: arg,
                        isAutocompleteOnly: exact.expectsArgument && arg.isEmpty
                    )
                ]
            }
            return []
        }

        // No space yet — match exact or prefix commands
        let token = full.lowercased()
        let matches = SlashCommandDefinition.all.filter { def in
            token == "/" || def.trigger.hasPrefix(token)
        }

        return matches.map { def in
            let isExactNoArg = (token == def.trigger) && !def.expectsArgument
            return SlashCommandAction(
                definition: def,
                argument: "",
                isAutocompleteOnly: !isExactNoArg
            )
        }
    }
}
