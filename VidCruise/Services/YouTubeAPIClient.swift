import Foundation

/// The YouTube Data API operations the app needs. All methods use async/await.
protocol YouTubeService: Sendable {
    func trendingVideos(regionCode: String, maxResults: Int) async throws -> [YouTubeVideo]
    func searchVideos(query: String, filters: SearchFilters, pageToken: String?, maxResults: Int) async throws -> VideoPage
    func searchChannels(query: String, pageToken: String?, maxResults: Int) async throws -> ChannelPage
    func channelVideos(channelID: String, pageToken: String?, maxResults: Int) async throws -> VideoPage
}

/// A small client for YouTube Data API v3.
///
/// It only calls official read-only endpoints:
/// - `videos.list` with `chart=mostPopular`
/// - `videos.list` with `id` for duration enrichment
/// - `search.list` with `type=video` or `type=channel`
///
/// It never extracts stream URLs and never calls undocumented endpoints.
struct YouTubeAPIClient: YouTubeService {
    private let session: URLSession
    private let apiKeyProvider: any APIKeyProviding
    private let baseURL = "https://www.googleapis.com/youtube/v3"

    init(session: URLSession = .shared, apiKeyProvider: any APIKeyProviding) {
        self.session = session
        self.apiKeyProvider = apiKeyProvider
    }

    /// Two-letter region code for trending content, with a US fallback.
    static var defaultRegionCode: String {
        guard let region = Locale.current.region?.identifier, region.count == 2 else {
            return "US"
        }
        return region
    }

    // MARK: - Trending

    func trendingVideos(regionCode: String = YouTubeAPIClient.defaultRegionCode, maxResults: Int = 20) async throws -> [YouTubeVideo] {
        let region = regionCode.isEmpty ? "US" : regionCode
        do {
            return try await fetchTrending(regionCode: region, maxResults: maxResults)
        } catch let error as YouTubeAPIError where error == .notFound && region != "US" {
            // Some regions do not have a trending chart. Fall back to the US chart.
            return try await fetchTrending(regionCode: "US", maxResults: maxResults)
        }
    }

    private func fetchTrending(regionCode: String, maxResults: Int) async throws -> [YouTubeVideo] {
        let url = try makeURL(
            path: "videos",
            query: [
                "part": "snippet,contentDetails",
                "chart": "mostPopular",
                "regionCode": regionCode,
                "maxResults": String(clamped(maxResults))
            ]
        )
        let response: VideoListResponse = try await perform(url)
        return response.items.map(mapVideoResource)
    }

    // MARK: - Search

    func searchVideos(query: String, filters: SearchFilters = .default, pageToken: String? = nil, maxResults: Int = 25) async throws -> VideoPage {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else {
            return VideoPage(videos: [], nextPageToken: nil)
        }

        var parameters: [String: String] = [
            "part": "snippet",
            "type": "video",
            "q": trimmedQuery,
            "order": filters.order.rawValue,
            "maxResults": String(clamped(maxResults))
        ]

        if let duration = filters.duration.apiValue {
            parameters["videoDuration"] = duration
        }
        if let publishedAfter = filters.uploadDate.publishedAfter() {
            parameters["publishedAfter"] = YouTubeDateParser.string(from: publishedAfter)
        }
        if let pageToken, !pageToken.isEmpty {
            parameters["pageToken"] = pageToken
        }

        let url = try makeURL(path: "search", query: parameters)
        let response: SearchListResponse = try await perform(url)
        let videos = response.items.compactMap(mapSearchVideo)

        // Search results omit duration. Enrich them with one extra read-only call.
        let durations = await fetchDurations(for: videos.map(\.id))
        let enriched = videos.map { video in
            video.durationSeconds == nil ? video.withDuration(durations[video.id]) : video
        }

        return VideoPage(videos: enriched, nextPageToken: response.nextPageToken)
    }

    func searchChannels(query: String, pageToken: String? = nil, maxResults: Int = 20) async throws -> ChannelPage {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else {
            return ChannelPage(channels: [], nextPageToken: nil)
        }

        var parameters: [String: String] = [
            "part": "snippet",
            "type": "channel",
            "q": trimmedQuery,
            "order": "relevance",
            "maxResults": String(clamped(maxResults))
        ]
        if let pageToken, !pageToken.isEmpty {
            parameters["pageToken"] = pageToken
        }

        let url = try makeURL(path: "search", query: parameters)
        let response: SearchListResponse = try await perform(url)
        return ChannelPage(
            channels: response.items.compactMap(mapSearchChannel),
            nextPageToken: response.nextPageToken
        )
    }

    func channelVideos(channelID: String, pageToken: String? = nil, maxResults: Int = 25) async throws -> VideoPage {
        guard !channelID.isEmpty else {
            return VideoPage(videos: [], nextPageToken: nil)
        }

        var parameters: [String: String] = [
            "part": "snippet",
            "type": "video",
            "channelId": channelID,
            "order": "date",
            "maxResults": String(clamped(maxResults))
        ]
        if let pageToken, !pageToken.isEmpty {
            parameters["pageToken"] = pageToken
        }

        let url = try makeURL(path: "search", query: parameters)
        let response: SearchListResponse = try await perform(url)
        let videos = response.items.compactMap(mapSearchVideo)
        let durations = await fetchDurations(for: videos.map(\.id))
        let enriched = videos.map { video in
            video.durationSeconds == nil ? video.withDuration(durations[video.id]) : video
        }

        return VideoPage(videos: enriched, nextPageToken: response.nextPageToken)
    }

    // MARK: - Duration enrichment

    /// Fetches `contentDetails.duration` for up to 50 videos per request.
    /// A failure here does not hide the search results; badges simply stay empty.
    private func fetchDurations(for videoIDs: [String]) async -> [String: Int] {
        guard !videoIDs.isEmpty else { return [:] }
        var durations: [String: Int] = [:]

        for start in stride(from: 0, to: videoIDs.count, by: 50) {
            let end = min(start + 50, videoIDs.count)
            let chunk = Array(videoIDs[start..<end])
            do {
                let url = try makeURL(
                    path: "videos",
                    query: [
                        "part": "contentDetails",
                        "id": chunk.joined(separator: ",")
                    ]
                )
                let response: VideoListResponse = try await perform(url)
                for item in response.items {
                    if let seconds = ISO8601DurationParser.seconds(from: item.contentDetails?.duration), seconds > 0 {
                        durations[item.id] = seconds
                    }
                }
            } catch is CancellationError {
                return durations
            } catch {
                continue
            }
        }
        return durations
    }

    // MARK: - Mapping

    private func mapVideoResource(_ resource: VideoResource) -> YouTubeVideo {
        YouTubeVideo(
            id: resource.id,
            title: resource.snippet.title.youtubeDecoded(),
            channelTitle: resource.snippet.channelTitle.youtubeDecoded(),
            channelID: resource.snippet.channelId,
            descriptionText: resource.snippet.description.youtubeDecoded(),
            publishedAt: YouTubeDateParser.date(from: resource.snippet.publishedAt),
            thumbnailURL: resource.snippet.thumbnails.bestURL,
            durationSeconds: durationSeconds(from: resource.contentDetails?.duration)
        )
    }

    private func mapSearchVideo(_ item: SearchResultItem) -> YouTubeVideo? {
        guard let videoID = item.id.videoId, !videoID.isEmpty else { return nil }
        return YouTubeVideo(
            id: videoID,
            title: item.snippet.title.youtubeDecoded(),
            channelTitle: (item.snippet.channelTitle ?? "YouTube").youtubeDecoded(),
            channelID: item.snippet.channelId,
            descriptionText: item.snippet.description.youtubeDecoded(),
            publishedAt: YouTubeDateParser.date(from: item.snippet.publishedAt),
            thumbnailURL: item.snippet.thumbnails.bestURL,
            durationSeconds: nil
        )
    }

    private func mapSearchChannel(_ item: SearchResultItem) -> YouTubeChannel? {
        guard let channelID = item.id.channelId ?? Optional(item.snippet.channelId), !channelID.isEmpty else {
            return nil
        }
        return YouTubeChannel(
            id: channelID,
            title: item.snippet.title.youtubeDecoded(),
            descriptionText: item.snippet.description.youtubeDecoded(),
            thumbnailURL: item.snippet.thumbnails.bestURL,
            publishedAt: YouTubeDateParser.date(from: item.snippet.publishedAt)
        )
    }

    private func durationSeconds(from rawDuration: String?) -> Int? {
        guard let seconds = ISO8601DurationParser.seconds(from: rawDuration), seconds > 0 else {
            return nil
        }
        return seconds
    }

    // MARK: - Networking

    private func makeURL(path: String, query: [String: String]) throws -> URL {
        let key: String
        do {
            key = try apiKeyProvider.readAPIKey()
        } catch let error as YouTubeAPIError {
            throw error
        } catch {
            throw YouTubeAPIError.keychain(error.localizedDescription)
        }

        guard var components = URLComponents(string: "\(baseURL)/\(path)") else {
            throw YouTubeAPIError.invalidRequest
        }

        var queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        queryItems.append(URLQueryItem(name: "key", value: key))
        components.queryItems = queryItems

        guard let url = components.url else {
            throw YouTubeAPIError.invalidRequest
        }
        return url
    }

    private func perform<Response: Decodable & Sendable>(_ url: URL) async throws -> Response {
        try Task.checkCancellation()

        var request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw YouTubeAPIError.server("The server response was not valid.")
            }

            guard (200..<300).contains(httpResponse.statusCode) else {
                let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data)
                throw Self.mapHTTPError(status: httpResponse.statusCode, envelope: envelope)
            }

            do {
                return try JSONDecoder().decode(Response.self, from: data)
            } catch {
                throw YouTubeAPIError.decoding
            }
        } catch let error as YouTubeAPIError {
            throw error
        } catch let error as URLError {
            throw Self.mapURLError(error)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw YouTubeAPIError.server("Something went wrong. Try again.")
        }
    }

    private static func mapURLError(_ error: URLError) -> YouTubeAPIError {
        switch error.code {
        case .cancelled:
            return .cancelled
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
            return .network("No Internet connection. Check your network and try again.")
        case .timedOut:
            return .network("The request timed out. Try again.")
        default:
            return .network("Network error. Check your connection and try again.")
        }
    }

    private static func mapHTTPError(status: Int, envelope: APIErrorEnvelope?) -> YouTubeAPIError {
        let detail = envelope?.error.errors?.first
        let reason = detail?.reason ?? ""
        let message = detail?.message ?? envelope?.error.message ?? ""

        switch status {
        case 400:
            if reason == "keyInvalid" || reason == "keyExpired" || message.localizedCaseInsensitiveContains("API key") {
                return .invalidAPIKey
            }
            return .server(message.isEmpty ? "YouTube rejected the request." : message)
        case 401:
            return .invalidAPIKey
        case 403:
            if reason == "quotaExceeded" || reason == "dailyLimitExceeded" {
                return .quotaExceeded
            }
            if reason == "rateLimitExceeded" || reason == "userRateLimitExceeded" {
                return .rateLimited
            }
            if reason == "keyInvalid" || reason == "keyExpired" || reason == "ipRefererBlocked" || reason == "ipLocationBlock" {
                return .invalidAPIKey
            }
            return .accessDenied(message.isEmpty ? "YouTube denied this request. Check the API key restrictions." : message)
        case 404:
            return .notFound
        case 429:
            return .rateLimited
        default:
            return .server(message.isEmpty ? "YouTube returned HTTP \(status)." : message)
        }
    }

    private func clamped(_ value: Int) -> Int {
        min(max(value, 1), 50)
    }
}

private extension YouTubeVideo {
    func withDuration(_ seconds: Int?) -> YouTubeVideo {
        YouTubeVideo(
            id: id,
            title: title,
            channelTitle: channelTitle,
            channelID: channelID,
            descriptionText: descriptionText,
            publishedAt: publishedAt,
            thumbnailURL: thumbnailURL,
            durationSeconds: seconds
        )
    }
}
