import Foundation

/// Formats durations for video badges such as `4:07` or `1:02:09`.
enum DurationFormatter {
    static func string(fromSeconds seconds: Int?) -> String? {
        guard let seconds, seconds > 0 else { return nil }
        let hours = seconds / 3_600
        let minutes = (seconds % 3_600) / 60
        let remainingSeconds = seconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
        }
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }
}

/// Parses YouTube's ISO 8601 video durations such as `PT1H2M3S` and `P0D`.
enum ISO8601DurationParser {
    static func seconds(from value: String?) -> Int? {
        guard let value, value.hasPrefix("P") else { return nil }

        var total = 0
        var currentNumber = ""
        var inTimeSection = false

        for character in value.dropFirst() {
            if character == "T" {
                inTimeSection = true
                continue
            }

            if character.isNumber {
                currentNumber.append(character)
                continue
            }

            guard let number = Int(currentNumber) else { return nil }
            currentNumber = ""

            switch character {
            case "D":
                total += number * 86_400
            case "H" where inTimeSection:
                total += number * 3_600
            case "M" where inTimeSection:
                total += number * 60
            case "S" where inTimeSection:
                total += number
            default:
                return nil
            }
        }

        guard currentNumber.isEmpty else { return nil }
        return total
    }
}

/// Parses the RFC 3339 timestamps that YouTube returns.
enum YouTubeDateParser {
    static func date(from value: String?) -> Date? {
        guard let value else { return nil }

        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: value) {
            return date
        }

        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: value)
    }

    static func string(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}

extension String {
    /// YouTube titles and descriptions contain HTML entities. Decode them once for display.
    func youtubeDecoded() -> String {
        guard contains("&") else { return self }

        var result = self
        if let numericRegex = try? NSRegularExpression(pattern: "&#(x?[0-9A-Fa-f]+);") {
            let matches = numericRegex.matches(in: result, range: NSRange(result.startIndex..., in: result))
            for match in matches.reversed() {
                guard match.numberOfRanges == 2,
                      let fullRange = Range(match.range(at: 0), in: result),
                      let valueRange = Range(match.range(at: 1), in: result) else {
                    continue
                }

                let rawValue = String(result[valueRange])
                let scalarValue: UInt32?
                if rawValue.lowercased().hasPrefix("x") {
                    scalarValue = UInt32(rawValue.dropFirst(), radix: 16)
                } else {
                    scalarValue = UInt32(rawValue, radix: 10)
                }

                if let scalarValue, let scalar = UnicodeScalar(scalarValue) {
                    result.replaceSubrange(fullRange, with: String(scalar))
                }
            }
        }

        let namedEntities: [(String, String)] = [
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&apos;", "'"),
            ("&#39;", "'"),
            ("&nbsp;", " "),
            ("&amp;", "&")
        ]

        for (entity, replacement) in namedEntities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        return result
    }
}
