import Foundation

/// 云输入：把拼音发给在线输入法接口，取回整句结果
final class CloudInput {
    private let session: URLSession
    private var task: URLSessionTask?
    private var cache: [String: [String]] = [:]
    private var cacheOrder: [String] = []

    init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 3
        cfg.timeoutIntervalForResource = 5
        session = URLSession(configuration: cfg)
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    /// 结果在主线程回调
    func fetch(_ query: String, provider: CloudProvider, completion: @escaping ([String]) -> Void) {
        let key = provider.rawValue + ":" + query
        if let hit = cache[key] {
            completion(hit)
            return
        }
        cancel()
        guard let url = url(for: query, provider: provider) else { return }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        task = session.dataTask(with: req) { [weak self] data, _, error in
            guard error == nil, let data else { return }
            let results = provider == .google
                ? CloudInput.parseGoogle(data, queryLength: query.replacingOccurrences(of: "'", with: "").count)
                : CloudInput.parseBaidu(data, queryLength: query.replacingOccurrences(of: "'", with: "").count)
            DispatchQueue.main.async {
                guard let self else { return }
                if !results.isEmpty {
                    self.cache[key] = results
                    self.cacheOrder.append(key)
                    if self.cacheOrder.count > 80 { self.cache.removeValue(forKey: self.cacheOrder.removeFirst()) }
                }
                completion(results)
            }
        }
        task?.resume()
    }

    private func url(for query: String, provider: CloudProvider) -> URL? {
        var c: URLComponents
        switch provider {
        case .google:
            c = URLComponents(string: "https://inputtools.google.com/request")!
            c.queryItems = [
                .init(name: "text", value: query.replacingOccurrences(of: "'", with: "")),
                .init(name: "itc", value: "zh-t-i0-pinyin"),
                .init(name: "num", value: "3"),
                .init(name: "cp", value: "0"), .init(name: "cs", value: "1"),
                .init(name: "ie", value: "utf-8"), .init(name: "oe", value: "utf-8"),
            ]
        case .baidu:
            c = URLComponents(string: "https://olime.baidu.com/py")!
            c.queryItems = [
                .init(name: "input", value: query),
                .init(name: "inputtype", value: "py"),
                .init(name: "bg", value: "0"), .init(name: "ed", value: "3"),
                .init(name: "result", value: "hanzi"),
                .init(name: "resultcoding", value: "utf-8"),
                .init(name: "ch_en", value: "0"),
                .init(name: "clientinfo", value: "web"),
                .init(name: "version", value: "1"),
            ]
        }
        return c.url
    }

    /// ["SUCCESS",[["nihao",["你好",...],[],{"matched_length":[5,...]}]]]
    static func parseGoogle(_ data: Data, queryLength: Int) -> [String] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [Any],
              root.first as? String == "SUCCESS",
              let groups = root.dropFirst().first as? [Any],
              let group = groups.first as? [Any], group.count >= 2,
              let words = group[1] as? [String] else { return [] }
        var lengths: [Int]?
        if group.count >= 4, let info = group[3] as? [String: Any] {
            lengths = info["matched_length"] as? [Int]
        }
        return words.enumerated().compactMap { i, w in
            if let l = lengths, i < l.count, l[i] < queryLength { return nil }
            return w
        }
    }

    /// {"result":[[["你好",5,{"pinyin":"ni'hao"}],...],"ni'hao"],"status":"T"}
    static func parseBaidu(_ data: Data, queryLength: Int) -> [String] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = root["result"] as? [Any],
              let list = result.first as? [Any] else { return [] }
        return list.compactMap { item in
            guard let arr = item as? [Any], let w = arr.first as? String else { return nil }
            // 第二项是匹配的拼音长度，只要整句结果
            if arr.count > 1, let n = arr[1] as? Int, n < queryLength { return nil }
            return w
        }
    }
}
