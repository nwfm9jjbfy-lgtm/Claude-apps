import Foundation

/// OpenAI 兼容的聊天接口（默认 DeepSeek）。主 App 用来测试连接，键盘用来做 AI 联想和帮写。
final class AIClient {
    struct Config {
        var baseURL: String
        var model: String
        var apiKey: String
    }

    enum AIError: LocalizedError {
        case noKey, badURL, http(Int, String), empty

        var errorDescription: String? {
            switch self {
            case .noKey: return "还没有填写 API Key"
            case .badURL: return "接口地址不正确"
            case let .http(code, msg): return "请求失败（\(code)）：\(msg)"
            case .empty: return "没有返回内容"
            }
        }
    }

    private let session: URLSession

    init(timeout: TimeInterval = 20) {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = timeout
        cfg.timeoutIntervalForResource = timeout * 2
        session = URLSession(configuration: cfg)
    }

    static func endpoint(_ base: String) -> URL? {
        var b = base.trimmingCharacters(in: .whitespacesAndNewlines)
        while b.hasSuffix("/") { b.removeLast() }
        if b.hasSuffix("/chat/completions") { return URL(string: b) }
        return URL(string: b + "/chat/completions")
    }

    @discardableResult
    func chat(config: Config, system: String, user: String, maxTokens: Int, temperature: Double = 0.7,
              completion: @escaping (Result<String, Error>) -> Void) -> URLSessionTask? {
        guard !config.apiKey.isEmpty else {
            DispatchQueue.main.async { completion(.failure(AIError.noKey)) }
            return nil
        }
        guard let url = AIClient.endpoint(config.baseURL) else {
            DispatchQueue.main.async { completion(.failure(AIError.badURL)) }
            return nil
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        let body: [String: Any] = [
            "model": config.model,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user],
            ],
            "max_tokens": maxTokens,
            "temperature": temperature,
            "stream": false,
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let task = session.dataTask(with: req) { data, response, error in
            let result: Result<String, Error>
            if let error {
                result = .failure(error)
            } else if let http = response as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
                var msg = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                if let d = data, let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                   let err = obj["error"] as? [String: Any], let m = err["message"] as? String {
                    msg = m
                }
                result = .failure(AIError.http(http.statusCode, String(msg.prefix(200))))
            } else if let d = data,
                      let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                      let choices = obj["choices"] as? [[String: Any]],
                      let message = choices.first?["message"] as? [String: Any],
                      let content = message["content"] as? String,
                      !content.isEmpty {
                result = .success(content.trimmingCharacters(in: .whitespacesAndNewlines))
            } else {
                result = .failure(AIError.empty)
            }
            DispatchQueue.main.async { completion(result) }
        }
        task.resume()
        return task
    }

    /// 从模型回复里取出 JSON 字符串数组
    static func parseList(_ text: String) -> [String] {
        if let start = text.firstIndex(of: "["), let end = text.lastIndex(of: "]"), start < end,
           let data = String(text[start ... end]).data(using: .utf8),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [Any] {
            return arr.compactMap { $0 as? String }.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        return text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " -•*0123456789.、\"“”")) }
            .filter { !$0.isEmpty }
    }
}
