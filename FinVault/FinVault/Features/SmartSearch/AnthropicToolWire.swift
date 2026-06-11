import Foundation

// Minimal Anthropic Messages-API wire types for the tool-use round-trip.
// Self-contained in the app target because AIKit's ClaudeProvider request types are
// `private` and text-only. Only the fields SmartSearch needs are modelled.

// MARK: - Request

struct WireRequest: Encodable {
    let model: String
    let maxTokens: Int
    let system: String
    let messages: [WireMessage]
    let tools: [ToolDefinition]
    let stream: Bool

    enum CodingKeys: String, CodingKey {
        case model, system, messages, tools, stream
        case maxTokens = "max_tokens"
    }
}

struct WireMessage: Encodable {
    let role: String
    let content: [WireContent]
}

/// A single content block. Encodes as one of: text, tool_use, tool_result.
enum WireContent: Encodable {
    case text(String)
    case toolUse(id: String, name: String, input: [String: JSONValue])
    case toolResult(toolUseID: String, content: String)

    /// Rebuilds an outgoing block from a decoded assistant block so the assistant's
    /// tool_use turn can be echoed back verbatim alongside our tool_result.
    static func from(_ block: WireResponseContent) -> WireContent {
        switch block.type {
        case "tool_use":
            return .toolUse(id: block.id ?? "", name: block.name ?? "", input: block.input ?? [:])
        default:
            return .text(block.text ?? "")
        }
    }

    enum CodingKeys: String, CodingKey {
        case type, text, id, name, input
        case toolUseID = "tool_use_id"
        case content
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try c.encode("text", forKey: .type)
            try c.encode(text, forKey: .text)
        case .toolUse(let id, let name, let input):
            try c.encode("tool_use", forKey: .type)
            try c.encode(id, forKey: .id)
            try c.encode(name, forKey: .name)
            try c.encode(input, forKey: .input)
        case .toolResult(let toolUseID, let content):
            try c.encode("tool_result", forKey: .type)
            try c.encode(toolUseID, forKey: .toolUseID)
            try c.encode(content, forKey: .content)
        }
    }
}

// MARK: - Response

struct WireResponse: Decodable {
    let content: [WireResponseContent]
}

struct WireResponseContent: Decodable {
    let type: String
    let text: String?
    let id: String?
    let name: String?
    let input: [String: JSONValue]?
}

// MARK: - Tool schema

struct ToolDefinition: Encodable {
    let name: String
    let description: String
    let inputSchema: JSONSchema

    enum CodingKeys: String, CodingKey {
        case name, description
        case inputSchema = "input_schema"
    }
}

/// Tiny JSON-schema builder covering just what the queryTransactions tool needs.
indirect enum JSONSchema: Encodable {
    case object(properties: [String: JSONSchema], required: [String])
    case string(description: String?)
    case number(description: String?)
    case enumString([String], description: String?)

    static func string(description: String) -> JSONSchema { .string(description: description) }
    static func number(description: String) -> JSONSchema { .number(description: description) }

    enum CodingKeys: String, CodingKey {
        case type, description, properties, required
        case enumValues = "enum"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .object(let properties, let required):
            try c.encode("object", forKey: .type)
            try c.encode(properties, forKey: .properties)
            try c.encode(required, forKey: .required)
        case .string(let description):
            try c.encode("string", forKey: .type)
            try c.encodeIfPresent(description, forKey: .description)
        case .number(let description):
            try c.encode("number", forKey: .type)
            try c.encodeIfPresent(description, forKey: .description)
        case .enumString(let values, let description):
            try c.encode("string", forKey: .type)
            try c.encode(values, forKey: .enumValues)
            try c.encodeIfPresent(description, forKey: .description)
        }
    }
}

// MARK: - JSONValue (decode arbitrary tool input)

/// A minimal JSON value used to read Claude's `tool_use.input` object and to round-trip
/// it back when echoing the assistant turn. Supports the scalar types the tool uses.
enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case null

    var stringValue: String? {
        if case .string(let s) = self { return s }
        return nil
    }

    var decimalValue: Decimal? {
        switch self {
        case .number(let d): return Decimal(d)
        case .string(let s): return Decimal(string: s)
        default: return nil
        }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let b = try? c.decode(Bool.self) {
            self = .bool(b)
        } else if let d = try? c.decode(Double.self) {
            self = .number(d)
        } else if let s = try? c.decode(String.self) {
            self = .string(s)
        } else {
            self = .null
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let d): try c.encode(d)
        case .bool(let b):   try c.encode(b)
        case .null:          try c.encodeNil()
        }
    }
}
