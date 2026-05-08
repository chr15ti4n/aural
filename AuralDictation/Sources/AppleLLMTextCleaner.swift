import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

enum AppleLLMTextCleaner {
    static func clean(userText: String, userInstruction: String, systemPrompt: String) async throws -> String {
#if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession()
            let prompt = """
            \(systemPrompt)

            ANWEISUNG:
            \(userInstruction.isEmpty ? "(keine)" : userInstruction)

            NUTZTEXT:
            \(userText)
            """

            let response = try await session.respond(to: prompt)
            return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        }
#endif
        return userText
    }
}
