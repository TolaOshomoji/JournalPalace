// Copyright © 2026 Tola Oshomoji. All rights reserved.

import Foundation

enum APIKeys {
    static var huggingFaceModelID: String {
        value(for: "HF_MODEL_ID", default: "stabilityai/stable-diffusion-xl-base-1.0")
    }

    static var huggingFaceProvider: String { value(for: "HF_PROVIDER", default: "hf-inference") }
    static var proxyURL: String { value(for: "PROXY_URL") }
    static var proxySecret: String { value(for: "PROXY_SECRET") }

    private static func value(for key: String, default fallback: String = "") -> String {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !value.isEmpty, !value.hasPrefix("$(") else {
            return fallback
        }
        return value
    }
}
